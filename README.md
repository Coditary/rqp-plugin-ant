# rqp-plugin-ant

ReqPack Lua plugin for legacy Apache Ant dependency management through Apache Ivy.

Plugin wraps `ant` and a plugin-owned `ivy.jar` bootstrap. It generates a synthetic Ant workspace, tracks requested dependencies in local state, and reuses one shared Ivy cache under plugin data root.

## Package Syntax

- `organisation:module:revision`

Examples:

```bash
rqp install ant commons-lang:commons-lang:2.6
rqp install ant org.slf4j:slf4j-api:2.0.17
```

## Supported ReqPack Paths

- `install`
- `installLocal`
- `remove`
- `update`
- `list`
- `search`
- `info`
- `outdated`

## Runtime And Cache

- required runtime binary: `ant`
- plugin bootstraps `ivy-2.5.3.jar` into `.reqpack-data/ant/downloads/`
- shared Ivy user home: `.reqpack-data/ant/ivy-home/`
- synthetic workspace: `.reqpack-data/ant/workspace/`
- tracked dependency state: `.reqpack-data/ant/state/packages.json`

Plugin avoids normal use of global `~/.ivy2` and keeps generated files under one plugin-owned root.

## Important V1 Limits

- plugin manages dependencies, not arbitrary user build targets
- `installLocal` is unsupported
- `outdated` returns empty list by design
- `search` uses Ivy listmodules first and falls back to Maven Central search for public packages

## Testing

Run hermetic plugin tests from plugin root:

```bash
rqp test-plugin --plugin ./run.lua --preset core
```
