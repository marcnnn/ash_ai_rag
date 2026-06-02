# AshAiRag

> [!WARNING]
> **🚧 Draft / Work in progress — v0.1.0 scaffold.** API will change. Not
> published to Hex. Depends on a pending [`Rag.VectorStore.Ash` PR](https://github.com/marcnnn/rag_ex/tree/feat/ash-vector-store)
> upstream in `rag_ex` and uses a `path:` dep against a local fork in the
> meantime. Use only for evaluation and feedback.

Ash extension that adds a `rag` DSL block for declaring chunked,
retrieval-augmented-generation-style storage on Ash resources.

## The stack

AshAiRag is the glue between two libraries that each own a distinct concern:

```
┌─────────────────────────────────────────────────┐
│  ash_ai_rag (this)                              │
│  - `rag do chunked do ... end end` DSL          │
│  - regenerate-chunks action + lifecycle         │
│    (:after_action / :ash_oban / :manual)        │
│  - AshAiRag.Store.build/1 bridge to Rag stores  │
└────────────────┬──────────────────┬─────────────┘
                 │                  │
           ┌─────▼──────┐   ┌───────▼─────┐
           │   ash_ai   │   │   rag_ex    │
           │ vectorize, │   │ pipelines,  │
           │ embedding, │   │ chunkers,   │
           │ tool DSL   │   │ retrievers, │
           │            │   │ rerankers   │
           └────────────┘   └─────────────┘
```

- [`ash_ai`](https://github.com/ash-project/ash_ai) — vector storage primitives,
  tool DSL, ReqLLM-backed embeddings.
- [`rag_ex`](https://github.com/nshkrdotcom/rag_ex) — pipelines, chunkers
  (recursive / semantic / sentence / paragraph / format-aware), retrievers
  (semantic / hybrid / fulltext / graph), rerankers, RRF, dedup, eval.
- **`ash_ai_rag`** (this) — declarative chunking lifecycle for Ash resources.

## Installation

```elixir
def deps do
  [
    {:ash_ai_rag, "~> 0.1"}
  ]
end
```

This package depends on `Rag.VectorStore.Ash` in `rag_ex`. While that contribution
is pending upstream, depend on the local fork via a `path` dependency.

## Usage

### 1. Declare chunking on the parent resource

```elixir
defmodule MyApp.Document do
  use Ash.Resource,
    extensions: [AshAiRag],
    data_layer: AshPostgres.DataLayer

  attributes do
    uuid_primary_key :id
    attribute :title, :string, public?: true
    attribute :body, :string, public?: true
  end

  relationships do
    has_many :chunks, MyApp.Document.Chunk
  end

  actions do
    defaults [:create, :read, :update, :destroy]
  end

  rag do
    chunked do
      text fn r -> r.body end
      used_attributes [:body]
      chunker %Rag.Chunker.Recursive{max_chars: 1000}
      chunk_resource MyApp.Document.Chunk
      strategy :ash_oban
    end
  end

  oban do
    triggers do
      trigger :ash_ai_regenerate_chunks do
        action :ash_ai_regenerate_chunks
        worker_module_name MyApp.Workers.RegenerateChunks
        queue :ash_ai
      end
    end
  end
end
```

The extension generates an `:ash_ai_regenerate_chunks` update action that
splits the source text, bulk-deletes existing chunks for the record, and
bulk-creates replacements. The action is wired into the configured strategy:

| Strategy | When chunks regenerate |
|---|---|
| `:after_action` | Synchronously after the parent transaction commits. Avoid for long text. |
| `:manual` | Only when you call `ash_ai_regenerate_chunks` yourself. |
| `:ash_oban` (recommended) | Async via an AshOban trigger you define separately. |

### 2. Define the chunk resource with `ash_ai`'s `vectorize` block

```elixir
defmodule MyApp.Document.Chunk do
  use Ash.Resource,
    extensions: [AshAi],
    data_layer: AshPostgres.DataLayer

  attributes do
    uuid_primary_key :id
    attribute :content, :string, allow_nil?: false, public?: true
    attribute :chunk_index, :integer
    attribute :start_byte, :integer
    attribute :end_byte, :integer
  end

  relationships do
    belongs_to :document, MyApp.Document
  end

  actions do
    defaults [:create, :read, :update, :destroy]
  end

  vectorize do
    embedding_model AshAi.EmbeddingModels.ReqLLM
    attributes content: :embedding
  end
end
```

The chunk resource doesn't need to know AshAiRag exists. It's a plain Ash
resource with a `content` attribute, plus ash_ai's `vectorize` block to
populate `:embedding`. AshAiRag wires the two together at the parent's
lifecycle.

### 3. Retrieve via rag_ex pipelines

`AshAiRag.Store.build/1` returns a `%Rag.VectorStore.Ash{}` configured from
the chunk resource. Plug it into any rag_ex pipeline:

```elixir
store = AshAiRag.Store.build(MyApp.Document.Chunk)

{embedding_model, opts} =
  AshAi.Info.vectorize_embedding_model!(MyApp.Document.Chunk)

embed = fn texts ->
  {:ok, vecs} = embedding_model.generate(texts, opts)
  vecs
end

%Rag.Generation{}
|> Rag.Generation.new("How do I configure pgvector indexes?")
|> Rag.Embedding.generate_embedding(embed)
|> Rag.Retrieval.retrieve(:semantic, fn gen ->
  {:ok, results} = Rag.VectorStore.Store.search(store, gen.query_embedding, limit: 10)
  results
end)
|> Rag.Generation.build_context(&MyApp.Rag.context/2)
|> Rag.Generation.build_prompt(&MyApp.Rag.prompt/2)
|> Rag.Generation.generate_response(response_fn)
```

### 4. (Optional) expose retrieval as an AshAi tool

```elixir
tools do
  tool :search_documents, MyApp.Document.Chunk, :read,
    description: "Semantic search over document chunks."
end
```

## DSL reference

The full `rag do chunked do ... end end` schema is documented in
`AshAiRag.Dsl` — open in your editor for the option list with defaults and docs.

## Status

`v0.1` covers chunking lifecycle + the `AshAiRag.Store.build/1` bridge. Not yet
covered: retriever helpers, reranker integration, pipeline DSL, hybrid search
helpers. Those can land later once the API surface stabilizes.

`Rag.VectorStore.Ash` (the storage backend) is currently a pending PR against
[nshkrdotcom/rag_ex](https://github.com/nshkrdotcom/rag_ex); this library
depends on it landing or on a path-dep to the fork.
