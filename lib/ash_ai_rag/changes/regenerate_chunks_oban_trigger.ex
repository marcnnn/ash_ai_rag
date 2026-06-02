if Code.ensure_loaded?(AshOban) do
  defmodule AshAiRag.Changes.RegenerateChunksObanTrigger do
    @moduledoc """
    Installed on every parent action by `AshAiRag.Transformers.Chunked` when a
    `chunked` block uses `strategy: :ash_oban`. Runs the configured AshOban
    trigger after the parent's transaction commits — but only when one of the
    chunked block's `used_attributes` has changed (or always, if unset).
    """
    use Ash.Resource.Change

    def change(changeset, opts, context) do
      Ash.Changeset.after_action(changeset, fn changeset, record ->
        chunked = Keyword.fetch!(opts, :chunked)
        action_name = Keyword.fetch!(opts, :action_name)
        trigger_name = Keyword.fetch!(opts, :trigger_name)

        cond do
          changeset.action.name == action_name ->
            {:ok, record}

          !relevant_change?(changeset, chunked) ->
            {:ok, record}

          true ->
            %Oban.Job{} =
              AshOban.run_trigger(
                record,
                trigger_name,
                Keyword.take(Ash.Context.to_opts(context), [:actor, :tenant])
              )

            {:ok, record}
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
end
