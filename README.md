# Vision

Vision is a Ruby toolkit for RAG-style workflows:

- Loaders (read files → normalized text)
- Chunkers (split text into overlapping chunks)
- Embedders (text → vectors)
- Stores (persist & search vectors; pgvector out of the box)
- Ingestion pipeline (load → chunk → embed → store)
- Similarity search (top-k by cosine; optional L2/dot)
- Rails integration (models, migration, generator)
- CLI (ingest, search, info)
- Config system (embedder, chunker, store, dims)
- Batching/retries/logging (robust network ops)

## Quick Start

```ruby
require "vision"

Vision.configure do |c|
  c.dims = 384
  c.embedder = Vision::Embedders::RandomEmbedder.new(dims: c.dims, seed: 42)
  c.chunker = Vision::Chunkers::OverlapChunker.new(max_chars: 1000, overlap: 100)
  c.store = Vision::Stores::MemoryStore.new(dims: c.dims)
end

pipeline = Vision::Pipeline.new
pipeline.ingest(paths: ["./docs"]) # loads .txt/.md

results = Vision.search("what is in docs?", k: 5)
puts results.map { |r| [r[:score], r[:metadata]] }.inspect
```

## Configuration

- dims: embedding dimension (e.g., 384, 512, 768)
- embedder: `Vision::Embedders::RandomEmbedder` (dev) or `Vision::Embedders::OpenAIEmbedder`
- chunker: `Vision::Chunkers::OverlapChunker.new(max_chars:, overlap:)`
- store: `Vision::Stores::MemoryStore` or `Vision::Stores::PgvectorStore`
- batch_size, max_retries, retry_backoff, logger.level

Example:
```ruby
Vision.configure do |c|
  c.dims = 384
  c.embedder = Vision::Embedders::OpenAIEmbedder.new(dims: c.dims, model: "text-embedding-3-small")
  c.chunker = Vision::Chunkers::OverlapChunker.new(max_chars: 1200, overlap: 150)
  c.store = Vision::Stores::PgvectorStore.new(dims: c.dims)
  c.batch_size = 64
  c.max_retries = 3
  c.retry_backoff = 0.5
  c.logger.level = Logger::INFO
end
```

## CLI

```bash
vision ingest --path ./docs
vision search --query "hello" --k 5
vision info

# Ingest into Postgres directly (pgvector)
VISION_DB=postgres://postgres:postgres@localhost:5432/vision_dev \
vision ingest --folder ./docs --use_pg --database_url $VISION_DB --dims 384

# Sync folder into Postgres (only changed files reindexed)
vision sync --folder ./docs --use_pg --database_url $VISION_DB --dims 384

# Prune rows for files removed from disk (pgvector only)
vision prune --folder ./docs --database_url $VISION_DB
```

## Components and Usage

### Loaders
- `Vision::Loaders::FileSystemLoader.new(paths:, exts: [".txt", ".md"], follow_symlinks: false)`
- Returns array of `{ content:, metadata: { path: ... } }` with UTF-8 normalized text.

### Chunkers
- `Vision::Chunkers::OverlapChunker.new(max_chars: 1000, overlap: 100)`
- `chunk(doc)` returns chunks as `{ content:, metadata: { offset:, length:, path: } }`.

### Embedders
- Random (no network): `Vision::Embedders::RandomEmbedder.new(dims:)`.
- OpenAI (optional): `Vision::Embedders::OpenAIEmbedder.new(dims:, model:)`
  - Requires `openai` gem and `OPENAI_API_KEY` in environment.

### Stores
- Memory: `Vision::Stores::MemoryStore.new(dims:)` — in-process only.
- Postgres/pgvector: `Vision::Stores::PgvectorStore.new(model: Vision::VectorRecord, dims:)`
  - Requires ActiveRecord + `vector` extension enabled.
  - Search metrics: cosine (`<=>`), L2 (`<->`), dot (`<#>`).

### Pipeline
- `Vision::Pipeline#ingest(paths:)`:
  - Loads files, chunks with file_hash, embeds in batches, stores vectors.
  - Returns number of chunks stored.

### Similarity Search
- High-level: `Vision.search("query", k: 5, metric: :cosine)`
- Direct store: `store.similarity_search(vector, k:, metric:)` where `vector = embedder.embed([query]).first`.

## Rails

Add to your Gemfile and run the installer:

```bash
bin/rails generate vision:install
bin/rails db:migrate
```

Then use `Vision::VectorRecord` for similarity search backed by pgvector.

Example in Rails console:
```ruby
embedder = Vision.config.embedder
q = embedder.embed(["find related chunks"]).first
Vision::VectorRecord.order_by_cosine(q).limit(5).pluck(:content, :metadata)
```

## Embeddings

By default, use `RandomEmbedder` (for dev). For production, set `OpenAIEmbedder` via `OPENAI_API_KEY`. See `Vision::Embedders::OpenAIEmbedder` for options.

## License

MIT

## Docker (pgvector)

Start a local Postgres with pgvector using Docker Compose:

```bash
cd vision
docker compose up -d

# Set env and run pg smoke
export DATABASE_URL=postgres://postgres:postgres@localhost:5432/vision_dev
bundle install
ruby pg_smoke.rb
```

Compose uses the `pgvector/pgvector:pg16` image and auto-enables the `vector` extension via `docker/initdb/00-create-extensions.sql`.

### Makefile shortcuts

```bash
cd vision
make up         # start pgvector
make logs       # tail container logs
make psql       # open psql shell
make smoke      # run pg_smoke.rb with default DATABASE_URL
make cli-pg-ingest   # demo CLI ingest into Postgres
make cli-pg-prune    # demo prune against Postgres
make down       # stop and remove volumes
```

## Indexes

For faster similarity search on large tables, create an IVFFlat index after loading data:

```sql
-- Cosine distance (recommended for normalized embeddings)
CREATE INDEX index_vision_vectors_on_embedding
  ON vision_vectors USING ivfflat (embedding vector_cosine_ops)
  WITH (lists = 100);

-- Alternate metrics
-- L2:  (embedding vector_l2_ops)
-- Dot: (embedding vector_ip_ops)

ANALYZE vision_vectors; -- update stats for planner
```

Sync/prune operations filter by `metadata->>'path'`. An index is created by default:

```sql
CREATE INDEX IF NOT EXISTS index_vision_vectors_on_path_text
  ON vision_vectors ((metadata ->> 'path'));
```

## Extensibility

- Custom Loader: implement `#load` returning `[ { content:, metadata: } ]`.
- Custom Chunker: implement `#chunk(doc)` returning chunk hashes.
- Custom Embedder: subclass `Vision::Embedders::Base` and implement `#embed(texts)`.
- Custom Store: subclass `Vision::Stores::Base` and implement `#add(records)` and `#similarity_search(vector, k:, metric:)`.

## Logging, Batching, Retries

- Logging via `Vision.config.logger` (default stdout, INFO level).
- Batching: `Vision.config.batch_size` controls embedder batch size.
- Retries/backoff around network operations (used by OpenAI + pipeline embedding).
