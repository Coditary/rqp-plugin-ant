# ReqPack Lua Plugin API Quick Reference

Short reference for this Ant legacy wrapper.

## Files You Usually Edit

- `metadata.json`
- `reqpack.lua`
- `run.lua`
- `scripts/install.lua`
- `scripts/remove.lua`
- `.reqpack-test/core/*.lua`
- `README.md`

## Wrapper Behavior

- runtime binary is `ant`
- plugin bootstraps `ivy-2.5.3.jar` with `curl`
- plugin writes synthetic `build.xml`, `ivy.xml`, and `ivysettings.xml`
- all shared cache and state live under `.reqpack-data/ant/`
- `install()` and `update()` resolve and retrieve through Ivy into plugin-owned cache
- `remove()` updates tracked state and syncs retrieved artifacts without purging shared Ivy cache
- `list()` prefers tracked state plus generated Ivy XML reports
- `search()` prefers generated Ivy `listmodules` output and falls back to Maven Central JSON search
- `info()` prefers exact tracked or requested coordinate lookup and falls back to Maven Central metadata when needed
- `outdated()` returns empty list in v1

## Required Methods

```lua
function plugin.getName() end
function plugin.getVersion() end
function plugin.getRequirements() end
function plugin.getCategories() end
function plugin.getMissingPackages(packages) end
function plugin.install(context, packages) end
function plugin.installLocal(context, path) end
function plugin.remove(context, packages) end
function plugin.update(context, packages) end
function plugin.list(context) end
function plugin.search(context, prompt) end
function plugin.info(context, packageName) end
function plugin.outdated(context) end
function plugin.shutdown() end
```

## Testing

```bash
rqp test-plugin --plugin ./run.lua --preset core
```

Plugin tests are hermetic and match exact command strings.
