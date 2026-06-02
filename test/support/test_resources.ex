defmodule AshAiRagTest.Domain do
  @moduledoc false
  use Ash.Domain, validate_config_inclusion?: false

  resources do
    allow_unregistered? true
  end
end

defmodule AshAiRagTest.Chunk do
  @moduledoc false
  use Ash.Resource,
    domain: AshAiRagTest.Domain,
    data_layer: Ash.DataLayer.Ets

  attributes do
    uuid_primary_key :id
    attribute :content, :string, allow_nil?: false, public?: true
    attribute :chunk_index, :integer, public?: true
    attribute :start_byte, :integer, public?: true
    attribute :end_byte, :integer, public?: true
  end

  relationships do
    belongs_to :document, AshAiRagTest.Document
  end

  actions do
    defaults [:create, :read, :update, :destroy]
  end
end

defmodule AshAiRagTest.Document do
  @moduledoc false
  use Ash.Resource,
    domain: AshAiRagTest.Domain,
    data_layer: Ash.DataLayer.Ets,
    extensions: [AshAiRag]

  attributes do
    uuid_primary_key :id
    attribute :body, :string, public?: true
  end

  relationships do
    has_many :chunks, AshAiRagTest.Chunk, destination_attribute: :document_id
  end

  actions do
    defaults [:create, :read, :update, :destroy]
  end

  rag do
    chunked do
      text(fn r -> r.body end)
      used_attributes [:body]
      chunker %Rag.Chunker.Recursive{max_chars: 200}
      chunk_resource AshAiRagTest.Chunk
      strategy :manual
    end
  end
end
