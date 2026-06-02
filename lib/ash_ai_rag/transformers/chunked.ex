defmodule AshAiRag.Transformers.Chunked do
  @moduledoc false
  use Spark.Dsl.Transformer

  import Spark.Dsl.Builder
  import Ash.Resource.Builder

  def after?(AshOban.Transformers.SetDefaults), do: false
  def after?(_), do: true

  def before?(AshOban.Transformers.SetDefaults), do: true
  def before?(_), do: false

  def transform(dsl) do
    dsl
    |> AshAiRag.Info.rag()
    |> Enum.reduce({:ok, dsl}, fn chunked, acc -> add_for_chunked(acc, chunked) end)
  end

  defbuilder add_for_chunked(dsl_state, chunked) do
    action_name = action_name(chunked)

    dsl_state
    |> add_regenerate_action(chunked, action_name)
    |> install_strategy(chunked, action_name)
  end

  defbuilder add_regenerate_action(dsl_state, chunked, action_name) do
    if action_name in existing_actions(dsl_state) do
      {:ok, dsl_state}
    else
      add_new_action(dsl_state, :update, action_name,
        accept: [],
        require_atomic?: false,
        changes: [
          %Ash.Resource.Change{
            change: {AshAiRag.Changes.RegenerateChunks, [chunked: chunked]},
            on: nil,
            only_when_valid?: true,
            description: nil,
            always_atomic?: false,
            where: []
          }
        ]
      )
    end
  end

  defbuilder install_strategy(dsl_state, chunked, action_name) do
    case chunked.strategy do
      :manual ->
        {:ok, dsl_state}

      :after_action ->
        add_change(
          dsl_state,
          {AshAiRag.Changes.RegenerateChunksAfterAction,
           [chunked: chunked, action_name: action_name]}
        )

      :ash_oban ->
        if Code.ensure_loaded?(AshOban) do
          trigger_name = chunked.ash_oban_trigger_name

          triggers = Spark.Dsl.Transformer.get_entities(dsl_state, [:oban, :triggers])

          unless Enum.any?(triggers, &(&1.name == trigger_name)) do
            raise """
            chunked block #{inspect(chunked.name)} uses strategy :ash_oban, but the
            ash_oban trigger :#{trigger_name} is not defined on this resource. Add it
            inside the `oban` block, e.g.:

                oban do
                  triggers do
                    trigger :#{trigger_name} do
                      action :#{action_name}
                      worker_module_name MyApp.Workers.RegenerateChunks
                      queue :ash_ai
                    end
                  end
                end
            """
          end

          add_change(
            dsl_state,
            {AshAiRag.Changes.RegenerateChunksObanTrigger,
             [chunked: chunked, action_name: action_name, trigger_name: trigger_name]}
          )
        else
          raise "AshOban must be loaded to use `strategy: :ash_oban` for a chunked block."
        end
    end
  end

  defp existing_actions(dsl_state) do
    dsl_state
    |> Ash.Resource.Info.actions()
    |> Enum.map(& &1.name)
  end

  defp action_name(%{name: :chunked}), do: :ash_ai_regenerate_chunks
  defp action_name(%{name: name}), do: :"ash_ai_regenerate_chunks_#{name}"
end
