defmodule AshAiRag.Changes.RegenerateChunksAfterAction do
  @moduledoc """
  Installed on every parent action by `AshAiRag.Transformers.Chunked` when a
  `chunked` block uses `strategy: :after_action`. Triggers the generated
  `ash_ai_regenerate_chunks` action synchronously after the parent's
  transaction commits — but only when one of the chunked block's
  `used_attributes` has changed (or always, if `used_attributes` is unset).
  """
  use Ash.Resource.Change

  def change(changeset, opts, context) do
    Ash.Changeset.after_action(changeset, fn changeset, record ->
      chunked = Keyword.fetch!(opts, :chunked)
      action_name = Keyword.fetch!(opts, :action_name)

      cond do
        changeset.action.name == action_name ->
          {:ok, record}

        !relevant_change?(changeset, chunked) ->
          {:ok, record}

        true ->
          record
          |> Ash.Changeset.for_update(
            action_name,
            %{},
            Ash.Context.to_opts(context)
          )
          |> Ash.update()
          |> case do
            {:ok, updated} -> {:ok, updated}
            {:error, error} -> {:error, error}
          end
      end
    end)
  end

  def atomic(changeset, opts, context) do
    {:ok, change(changeset, opts, context)}
  end

  defp relevant_change?(_changeset, %{used_attributes: nil}), do: true

  defp relevant_change?(changeset, %{used_attributes: attrs}) do
    Enum.any?(attrs, &Ash.Changeset.changing_attribute?(changeset, &1))
  end
end
