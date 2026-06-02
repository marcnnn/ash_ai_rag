defmodule AshAiRagTest do
  use ExUnit.Case, async: true

  alias AshAiRagTest.{Chunk, Document}

  describe "rag DSL" do
    test "exposes the chunked entity via AshAiRag.Info.rag/1" do
      [chunked] = AshAiRag.Info.rag(Document)

      assert chunked.name == :chunked
      assert chunked.chunk_resource == Chunk
      assert chunked.chunk_content_attribute == :content
      assert chunked.strategy == :manual
      assert chunked.used_attributes == [:body]
      assert %Rag.Chunker.Recursive{max_chars: 200} = chunked.chunker
    end

    test "chunked/2 looks up by name" do
      assert %AshAiRag.Chunked{} = AshAiRag.Info.chunked(Document, :chunked)
      assert AshAiRag.Info.chunked(Document, :nope) == nil
    end
  end

  describe "generated action" do
    test "regenerate_chunks action is added to the parent resource" do
      action = Ash.Resource.Info.action(Document, :ash_ai_regenerate_chunks)

      refute is_nil(action)
      assert action.type == :update
      assert action.accept == []
    end

    test "action carries the RegenerateChunks change" do
      action = Ash.Resource.Info.action(Document, :ash_ai_regenerate_chunks)

      assert Enum.any?(action.changes, fn change ->
               match?({AshAiRag.Changes.RegenerateChunks, _}, change.change)
             end)
    end
  end

  describe "Store.build/1" do
    test "returns a Rag.VectorStore.Ash configured from the chunk resource" do
      store = AshAiRag.Store.build(Chunk)

      assert %Rag.VectorStore.Ash{} = store
      assert store.resource == Chunk
      # No vectorize block on the test Chunk → falls back to :embedding
      assert store.embedding_attribute == :embedding
      assert store.content_attribute == :content
    end

    test "accepts overrides" do
      store =
        AshAiRag.Store.build(Chunk,
          embedding_attribute: :custom_vec,
          tenant: "t1"
        )

      assert store.embedding_attribute == :custom_vec
      assert store.tenant == "t1"
    end
  end
end
