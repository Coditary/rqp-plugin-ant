return {
  name = "ant remove tracked dependency",
  fixtureRoot = "/tmp/opencode/ant-remove-case",
  request = {
    action = "remove",
    system = "ant",
    flags = { "data-root=/tmp/opencode/ant-remove-case/.reqpack-data/ant" },
    packages = {
      { name = "commons-lang:commons-lang" }
    },
  },
  fixtureDirs = {
    ".reqpack-data/ant",
    ".reqpack-data/ant/state",
    ".reqpack-data/ant/downloads",
    ".reqpack-data/ant/workspace",
    ".reqpack-data/ant/reports",
    ".reqpack-data/ant/ivy-home",
    ".reqpack-data/ant/query/search",
    ".reqpack-data/ant/query/info",
  },
  fixtureFiles = {
    {
      path = ".reqpack-data/ant/state/packages.json",
      content = [[{
  "formatVersion": 1,
  "dependencies": [
    {
      "group": "commons-lang",
      "artifact": "commons-lang",
      "version": "2.6",
      "conf": "default"
    }
  ]
}
]],
    },
    {
      path = ".reqpack-data/ant/downloads/ivy-2.5.3.jar",
      content = "ivy-binary",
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
      match = "cat /tmp/opencode/ant-remove-case/.reqpack-data/ant/downloads/ivy-2.5.3.jar",
      exitCode = 0,
      stdout = "ivy-binary",
      stderr = "",
      success = true,
    },
    {
      match = "cat /tmp/opencode/ant-remove-case/.reqpack-data/ant/state/packages.json",
      exitCode = 0,
      stdout = [[{
  "formatVersion": 1,
  "dependencies": [
    {
      "group": "commons-lang",
      "artifact": "commons-lang",
      "version": "2.6",
      "conf": "default"
    }
  ]
}
]],
      stderr = "",
      success = true,
    },
    {
      match = "ant -f /tmp/opencode/ant-remove-case/.reqpack-data/ant/workspace/build.xml -nouserlib -noclasspath -lib /tmp/opencode/ant-remove-case/.reqpack-data/ant/downloads/ivy-2.5.3.jar -Divy.settings.file=/tmp/opencode/ant-remove-case/.reqpack-data/ant/workspace/ivysettings.xml -Divy.dep.file=/tmp/opencode/ant-remove-case/.reqpack-data/ant/workspace/ivy.xml -Divy.default.ivy.user.dir=/tmp/opencode/ant-remove-case/.reqpack-data/ant/ivy-home retrieve-all",
      exitCode = 0,
      stdout = "ant ivy sync ok\n",
      stderr = "",
      success = true,
    },
  },
  expect = {
    success = true,
    events = { "deleted", "success" },
    commands = {
      "command -v ant >/dev/null 2>&1",
      "cat /tmp/opencode/ant-remove-case/.reqpack-data/ant/downloads/ivy-2.5.3.jar",
      "cat /tmp/opencode/ant-remove-case/.reqpack-data/ant/state/packages.json",
      "ant -f /tmp/opencode/ant-remove-case/.reqpack-data/ant/workspace/build.xml -nouserlib -noclasspath -lib /tmp/opencode/ant-remove-case/.reqpack-data/ant/downloads/ivy-2.5.3.jar -Divy.settings.file=/tmp/opencode/ant-remove-case/.reqpack-data/ant/workspace/ivysettings.xml -Divy.dep.file=/tmp/opencode/ant-remove-case/.reqpack-data/ant/workspace/ivy.xml -Divy.default.ivy.user.dir=/tmp/opencode/ant-remove-case/.reqpack-data/ant/ivy-home retrieve-all"
    },
  }
}
