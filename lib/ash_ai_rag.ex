defmodule AshAiRag do
  @moduledoc """
  Ash extension that adds a `rag` DSL block for declaring chunked,
  retrieval-augmented-generation-style storage on Ash resources.

  AshAiRag is the glue layer in a three-package stack:

  - [`ash_ai`](https://github.com/ash-project/ash_ai) — vector storage primitives
    (`vectorize`), tool DSL, ReqLLM-backed embeddings.
  - [`rag_ex`](https://github.com/nshkrdotcom/rag_ex) — pipelines, chunkers,
    retrievers, rerankers, RRF, eval.
  - **`ash_ai_rag`** (this) — declarative chunking lifecycle for Ash resources,
    bridging the two: emits a regenerate-chunks action, wires it into
    `:after_action` / `:ash_oban` / `:manual` strategies, and provides a small
    helper to build a `Rag.VectorStore.Ash` from a configured chunk resource.

  ## Usage

  Declare chunking on the **parent** resource:

      defmodule MyApp.Document do
        use Ash.Resource, extensions: [AshAiRag], data_layer: AshPostgres.DataLayer

        attributes do
          uuid_primary_key :id
          attribute :body, :string, public?: true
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

  Define the chunk resource with `ash_ai`'s `vectorize` block — chunks embed
  via the normal path:

      defmodule MyApp.Document.Chunk do
        use Ash.Resource, extensions: [AshAi], data_layer: AshPostgres.DataLayer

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

        vectorize do
          embedding_model AshAi.EmbeddingModels.ReqLLM
          attributes content: :embedding
        end
      end

  Build a Rag-compatible store for retrieval pipelines via `AshAiRag.Store.build/1`.
  """

  use Spark.Dsl.Extension,
    sections: AshAiRag.Dsl.sections(),
    transformers: [AshAiRag.Transformers.Chunked]
end
