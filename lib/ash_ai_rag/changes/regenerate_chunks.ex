defmodule AshAiRag.Changes.RegenerateChunks do
  @moduledoc """
  Splits a record's source text via the configured `Rag.Chunker` and
  bulk-replaces chunk rows on the configured `chunk_resource`.

  Wired into the generated `ash_ai_regenerate_chunks` action by
  `AshAiRag.Transformers.Chunked`. Each strategy (`:after_action`, `:manual`,
  `:ash_oban`) routes through this action — it is the single integration point.

  The `chunk_resource` must define `:create` and `:destroy` actions accepting
  the configured content/foreign-key attributes. Defaults from
  `defaults [:create, :read, :update, :destroy]` are sufficient.
  """
  use Ash.Resource.Change

  require Ash.Query

  def change(changeset, opts, context) do
    Ash.Changeset.after_action(changeset, fn _changeset, record ->
      chunked = Keyword.fetch!(opts, :chunked)

      case regenerate(record, chunked, context) do
        :ok -> {:ok, record}
        {:error, error} -> {:error, error}
      end
    end)
  end

  def atomic(_changeset, _opts, _context), do: :ok

  defp regenerate(record, chunked, context) do
    case chunked.text.(record) do
      text when is_nil(text) or text == "" ->
        delete_existing(record, chunked, context)

      text when is_binary(text) ->
        chunker = chunker_for(chunked)
        chunks = Rag.Chunker.chunk(chunker, text, [])

        with :ok <- delete_existing(record, chunked, context) do
          insert_chunks(record, chunks, chunked, context)
        end
    end
  end

  defp delete_existing(record, chunked, context) do
    fk_attr = fk_attr!(record, chunked)
    parent_pkey = parent_pkey!(record)

    chunked.chunk_resource
    |> Ash.Query.do_filter([{fk_attr, parent_pkey}])
    |> Ash.bulk_destroy(:destroy, %{},
      return_errors?: true,
      strategy: [:stream, :atomic, :atomic_batches],
      actor: context.actor,
      tenant: context.tenant
    )
    |> case do
      %Ash.BulkResult{status: :success} -> :ok
      %Ash.BulkResult{errors: errors} -> {:error, errors}
    end
  end

  defp insert_chunks(_record, [], _chunked, _context), do: :ok

  defp insert_chunks(record, chunks, chunked, context) do
    fk_attr = fk_attr!(record, chunked)
    parent_pkey = parent_pkey!(record)
    accepted = Ash.Resource.Info.attribute_names(chunked.chunk_resource)

    inputs =
      Enum.map(chunks, fn %Rag.Chunker.Chunk{} = chunk ->
        %{}
        |> Map.put(chunked.chunk_content_attribute, chunk.content)
        |> Map.put(fk_attr, parent_pkey)
        |> maybe_put(accepted, :chunk_index, chunk.index)
        |> maybe_put(accepted, :start_byte, chunk.start_byte)
        |> maybe_put(accepted, :end_byte, chunk.end_byte)
        |> merge_metadata(accepted, chunk.metadata || %{})
      end)

    chunked.chunk_resource
    |> Ash.bulk_create(inputs, :create,
      return_errors?: true,
      actor: context.actor,
      tenant: context.tenant
    )
    |> case do
      %Ash.BulkResult{status: :success} -> :ok
      %Ash.BulkResult{errors: errors} -> {:error, errors}
    end
  end

  defp chunker_for(%{chunker: nil}), do: %Rag.Chunker.Recursive{}
  defp chunker_for(%{chunker: chunker}), do: chunker

  defp merge_metadata(input, accepted, metadata) do
    Enum.reduce(metadata, input, fn {key, value}, acc ->
      maybe_put(acc, accepted, key, value)
    end)
  end

  defp maybe_put(input, accepted, key, value) do
    if key in accepted, do: Map.put(input, key, value), else: input
  end

  defp parent_pkey!(record) do
    [pkey] = Ash.Resource.Info.primary_key(record.__struct__)
    Map.fetch!(record, pkey)
  end

  defp fk_attr!(record, chunked) do
    belongs_to = belongs_to_name!(record.__struct__, chunked)

    chunked.chunk_resource
    |> Ash.Resource.Info.relationship(belongs_to)
    |> Map.fetch!(:source_attribute)
  end

  defp belongs_to_name!(_parent_module, %{chunk_belongs_to: name}) when not is_nil(name),
    do: name

  defp belongs_to_name!(parent_module, %{chunk_resource: chunk_resource}) do
    chunk_resource
    |> Ash.Resource.Info.relationships()
    |> Enum.filter(&(&1.type == :belongs_to and &1.destination == parent_module))
    |> case do
      [rel] ->
        rel.name

      [] ->
        raise ArgumentError,
              "No belongs_to relationship on #{inspect(chunk_resource)} points to #{inspect(parent_module)}. Set `chunk_belongs_to:` explicitly."

      many ->
        raise ArgumentError,
              "Multiple belongs_to relationships on #{inspect(chunk_resource)} point to #{inspect(parent_module)}: #{inspect(Enum.map(many, & &1.name))}. Set `chunk_belongs_to:` explicitly."
    end
  end
end
