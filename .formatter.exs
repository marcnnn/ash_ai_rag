# Used by "mix format"
[
  import_deps: [:ash, :ash_ai],
  inputs: ["{mix,.formatter}.exs", "{config,lib,test}/**/*.{ex,exs}"],
  export: [
    locals_without_parens: [
      text: 1,
      used_attributes: 1,
      chunker: 1,
      chunk_resource: 1,
      chunk_belongs_to: 1,
      chunk_content_attribute: 1,
      strategy: 1,
      ash_oban_trigger_name: 1,
      define_update_action_for_manual_strategy?: 1
    ]
  ],
  locals_without_parens: [
    text: 1,
    used_attributes: 1,
    chunker: 1,
    chunk_resource: 1,
    chunk_belongs_to: 1,
    chunk_content_attribute: 1,
    strategy: 1,
    ash_oban_trigger_name: 1,
    define_update_action_for_manual_strategy?: 1
  ]
]
