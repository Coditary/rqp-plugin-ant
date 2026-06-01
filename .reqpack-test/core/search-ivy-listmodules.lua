return {
  name = "ant search ivy listmodules",
  fixtureRoot = "/tmp/opencode/ant-search-ivy-case",
  request = {
    action = "search",
    system = "ant",
    prompt = "commons-lang:commons-lang",
    flags = { "data-root=/tmp/opencode/ant-search-ivy-case/.reqpack-data/ant" },
  },
  fixtureDirs = {
    ".reqpack-data/ant",
    ".reqpack-data/ant/query/search",
    ".reqpack-data/ant/query/info",
    ".reqpack-data/ant/reports",
    ".reqpack-data/ant/downloads",
  },
  fixtureFiles = {
    {
      path = ".reqpack-data/ant/downloads/ivy-2.5.3.jar",
      content = "ivy-binary",
    },
    {
      path = ".reqpack-data/ant/reports/listmodules.properties",
      content = "reqpack.module.commons-lang.2.6=commons-lang\n",
    },
  },
  fakeExec = {
    {
      match = "command -v ant >/dev/null 2>&1",
      exitCode = 0,
      stdout = "",
      stderr = "",
      success = true,
    },
    {
      match = "cat /tmp/opencode/ant-search-ivy-case/.reqpack-data/ant/downloads/ivy-2.5.3.jar",
      exitCode = 0,
      stdout = "ivy-binary",
      stderr = "",
      success = true,
    },
    {
      match = "cat /tmp/opencode/ant-search-ivy-case/.reqpack-data/ant/state/packages.json",
      exitCode = 1,
      stdout = "",
      stderr = "cat: missing\n",
      success = false,
    },
    {
      match = "ant -f /tmp/opencode/ant-search-ivy-case/.reqpack-data/ant/workspace/build.xml -nouserlib -noclasspath -lib /tmp/opencode/ant-search-ivy-case/.reqpack-data/ant/downloads/ivy-2.5.3.jar -Divy.settings.file=/tmp/opencode/ant-search-ivy-case/.reqpack-data/ant/workspace/ivysettings.xml -Divy.dep.file=/tmp/opencode/ant-search-ivy-case/.reqpack-data/ant/workspace/ivy.xml -Divy.default.ivy.user.dir=/tmp/opencode/ant-search-ivy-case/.reqpack-data/ant/ivy-home -Dreqpack.search.organisation=commons-lang -Dreqpack.search.module=commons-lang search-modules",
      exitCode = 0,
      stdout = "ivy search ok\n",
      stderr = "",
      success = true,
    },
    {
      match = "cat /tmp/opencode/ant-search-ivy-case/.reqpack-data/ant/reports/listmodules.properties",
      exitCode = 0,
      stdout = "reqpack.module.commons-lang.2.6=commons-lang\n",
      stderr = "",
      success = true,
    },
  },
  expect = {
    success = true,
    commands = {
      "command -v ant >/dev/null 2>&1",
      "cat /tmp/opencode/ant-search-ivy-case/.reqpack-data/ant/downloads/ivy-2.5.3.jar",
      "cat /tmp/opencode/ant-search-ivy-case/.reqpack-data/ant/state/packages.json",
      "ant -f /tmp/opencode/ant-search-ivy-case/.reqpack-data/ant/workspace/build.xml -nouserlib -noclasspath -lib /tmp/opencode/ant-search-ivy-case/.reqpack-data/ant/downloads/ivy-2.5.3.jar -Divy.settings.file=/tmp/opencode/ant-search-ivy-case/.reqpack-data/ant/workspace/ivysettings.xml -Divy.dep.file=/tmp/opencode/ant-search-ivy-case/.reqpack-data/ant/workspace/ivy.xml -Divy.default.ivy.user.dir=/tmp/opencode/ant-search-ivy-case/.reqpack-data/ant/ivy-home -Dreqpack.search.organisation=commons-lang -Dreqpack.search.module=commons-lang search-modules",
      "cat /tmp/opencode/ant-search-ivy-case/.reqpack-data/ant/reports/listmodules.properties"
    },
    events = { "searched" },
    resultCount = 1,
    resultName = "commons-lang:commons-lang",
    resultVersion = "2.6",
  }
}
