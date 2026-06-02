defmodule AshAiRag.Info do
  @moduledoc "Introspection helpers for the `AshAiRag` extension."

  use Spark.InfoGenerator, extension: AshAiRag, sections: [:rag]

  @doc """
  Returns the `%AshAiRag.Chunked{}` entity with the given name, or `nil`.
  """
  @spec chunked(module | map, atom) :: AshAiRag.Chunked.t() | nil
  def chunked(dsl_or_module, name) do
    dsl_or_module
    |> rag()
    |> Enum.find(&(&1.name == name))
  end
end
