## Testing

### Running tests

Use the `rake` command to run the entire test suite. This runs on docker due to a dependency on Envoy.

### Unit tests

Unit tests don't need Envoy, but they load the generated Ruby protos. Generate those once (this step uses docker), then run the specs on your machine:

```sh
bundle exec rake compile_protos_ruby
bundle exec rspec spec/unit
```

### Lint

Run `bundle exec rubocop`. CI doesn't run it.

## Pull requests

Describe the change and the reason for it in the title and description, and link any issue it closes. There is no required title format.

If the change is user-facing, add a line under Unreleased in `CHANGELOG.md`. That covers changes to how the gem behaves and to its runtime dependencies, but not lint, CI or test changes.

`AGENTS.md` has the full command reference, an architecture overview and the repo's gotchas.
