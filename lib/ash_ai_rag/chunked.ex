defmodule AshAiRag.Chunked do
  @moduledoc "Target struct for the `chunked` DSL entity. See `AshAiRag.Dsl`."

  defstruct [
    :text,
    :used_attributes,
    :chunk_resource,
    :chunk_belongs_to,
    :__identifier__,
    name: :chunked,
    chunker: nil,
    chunk_content_attribute: :content,
    strategy: :ash_oban,
    ash_oban_trigger_name: :ash_ai_regenerate_chunks,
    define_update_action_for_manual_strategy?: true,
    __spark_metadata__: nil
  ]
end
