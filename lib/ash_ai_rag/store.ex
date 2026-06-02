defmodule AshAiRag.Store do
  @moduledoc """
  Bridges a chunked Ash resource to `Rag.VectorStore.Ash` so it can be plugged
  into any `rag_ex` pipeline.

  ## Example

      iex> store = AshAiRag.Store.build(MyApp.Document.Chunk)
      %Rag.VectorStore.Ash{resource: MyApp.Document.Chunk, embedding_attribute: :embedding, ...}

      iex> Rag.VectorStore.Store.search(store, query_embedding, limit: 10)

  This helper reads the chunk resource's `ash_ai` `vectorize` block to figure
  out the embedding attribute name. The chunk resource is expected to use
  `attributes content: :embedding` (or equivalent) inside `vectorize`.
  """

  @doc """
  Build a `%Rag.VectorStore.Ash{}` for the given chunk resource.

  ## Options

    * `:embedding_attribute` — override the embedding attribute (default: first
      attribute mapped by the resource's `vectorize` block, falling back to
      `:embedding`)
    * `:content_attribute` — defaults to `:content`
    * `:source_attribute`, `:metadata_attribute`, `:id_attribute` — optional overrides
    * `:tenant`, `:actor`, `:domain` — forwarded to every Ash call
  """
  @spec build(module, keyword) :: Rag.VectorStore.Ash.t()
  def build(chunk_resource, opts \\ []) when is_atom(chunk_resource) do
    Rag.VectorStore.Ash.new(
      Keyword.merge(
        [
          resource: chunk_resource,
          embedding_attribute: embedding_attribute_for(chunk_resource),
          content_attribute: Keyword.get(opts, :content_attribute, :content),
          source_attribute: Keyword.get(opts, :source_attribute),
          metadata_attribute: Keyword.get(opts, :metadata_attribute)
        ],
        opts
      )
    )
  end

  defp embedding_attribute_for(chunk_resource) do
    if Code.ensure_loaded?(AshAi.Info) and
         function_exported?(AshAi.Info, :vectorize_attributes!, 1) do
      case AshAi.Info.vectorize_attributes!(chunk_resource) do
        [{_source, target} | _] -> target
        _ -> :embedding
      end
    else
      :embedding
    end
  rescue
    _ -> :embedding
  end
end
