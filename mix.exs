defmodule AshAiRag.MixProject do
  use Mix.Project

  @description """
  RAG (retrieval-augmented generation) extension for Ash resources.
  Layers on top of ash_ai (vectorize storage) and rag_ex (pipelines + chunkers + retrievers).
  """

  @version "0.1.0"
  @source_url "https://github.com/marcnnn/ash_ai_rag"

  def project do
    [
      app: :ash_ai_rag,
      version: @version,
      elixir: "~> 1.18",
      elixirc_paths: elixirc_paths(Mix.env()),
      consolidate_protocols: Mix.env() == :prod,
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      description: @description,
      source_url: @source_url
    ]
  end

  def application do
    [extra_applications: [:logger]]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:ash, "~> 3.0"},
      {:ash_ai, "~> 0.7"},
      {:rag, path: "../rag_ex"},
      # rag_ex's GraphStore.Entity module gates on Ecto.Schema but references
      # Pgvector.Ecto.Vector unconditionally; we pull pgvector in to keep the
      # rag dep compiling. Drop once rag_ex tightens its gating.
      {:pgvector, "~> 0.3.0"},
      {:ash_oban, "~> 0.5", optional: true},
      {:ex_doc, "~> 0.40", only: [:dev, :test], runtime: false}
    ]
  end
end
