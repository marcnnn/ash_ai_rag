defmodule AshAiRag.Dsl do
  @moduledoc """
  Spark DSL definitions for AshAiRag.

  Adds a top-level `rag` section to Ash resources. Each `chunked` entity
  declares how the resource's text is split into chunks and stored on a
  related chunk resource, plus when those chunks get regenerated.

  See `AshAiRag` for the user-facing usage example.
  """

  @chunked_schema [
    name: [
      type: :atom,
      default: :chunked,
      doc:
        "Identifier for this chunked block. Use distinct names if the resource has multiple chunked blocks (e.g. body vs. summary)."
    ],
    text: [
      type: {:fun, 1},
      required: true,
      doc:
        "A function that takes a record and returns the source string to chunk. Return `nil` to clear chunks for that record."
    ],
    used_attributes: [
      type: {:list, :atom},
      doc:
        "If set, chunks are only regenerated when one of these attributes changes. Defaults to always regenerating."
    ],
    chunker: [
      type: :any,
      doc:
        "A `Rag.Chunker` struct (e.g. `%Rag.Chunker.Recursive{max_chars: 1000}`). Defaults to `%Rag.Chunker.Recursive{}` if `:rag` is loaded."
    ],
    chunk_resource: [
      type: {:spark, Ash.Resource},
      required: true,
      doc:
        "The Ash resource that stores chunk rows. Must define a `belongs_to` back to the parent and a content attribute (default: `:content`). Add a `vectorize` block on this resource to embed each chunk."
    ],
    chunk_belongs_to: [
      type: :atom,
      doc:
        "Name of the `belongs_to` relationship on `chunk_resource` that points to the parent. Defaults to introspecting `chunk_resource` for a single `belongs_to` whose destination matches the parent module."
    ],
    chunk_content_attribute: [
      type: :atom,
      default: :content,
      doc: "Attribute on `chunk_resource` that stores chunk text."
    ],
    strategy: [
      type: {:one_of, [:after_action, :manual, :ash_oban]},
      default: :ash_oban,
      doc:
        "When to regenerate chunks. `:after_action` runs synchronously after the parent transaction commits (avoid for long text). `:manual` exposes `ash_ai_regenerate_chunks` for you to call. `:ash_oban` (recommended default) schedules a background job."
    ],
    ash_oban_trigger_name: [
      type: :atom,
      default: :ash_ai_regenerate_chunks,
      doc:
        "Name of the AshOban trigger that runs `ash_ai_regenerate_chunks` when `strategy` is `:ash_oban`. You must define the trigger separately in the resource's `oban` block."
    ],
    define_update_action_for_manual_strategy?: [
      type: :boolean,
      default: true,
      doc:
        "If true, an `ash_ai_regenerate_chunks` update action is defined on the parent. The action splits the source text, deletes existing chunks for the record, and bulk-inserts replacements."
    ]
  ]

  @chunked %Spark.Dsl.Entity{
    name: :chunked,
    target: AshAiRag.Chunked,
    identifier: :name,
    schema: @chunked_schema
  }

  @rag %Spark.Dsl.Section{
    name: :rag,
    entities: [@chunked]
  }

  @doc false
  def sections, do: [@rag]
end
