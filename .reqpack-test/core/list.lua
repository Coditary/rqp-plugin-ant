return {
  name = "ant list tracked dependencies",
  fixtureRoot = "/tmp/opencode/ant-list-case",
  request = {
    action = "list",
    system = "ant",
    flags = { "data-root=/tmp/opencode/ant-list-case/.reqpack-data/ant" },
  },
  fixtureDirs = {
    ".reqpack-data/ant",
    ".reqpack-data/ant/state",
    ".reqpack-data/ant/reports",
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
      path = ".reqpack-data/ant/reports/resolve.xml",
      content = [[<ivy-report><dependencies><module organisation="commons-lang" name="commons-lang"><revision name="2.6"/></module></dependencies></ivy-report>]],
    },
  },
  fakeExec = {
    {
      match = "cat /tmp/opencode/ant-list-case/.reqpack-data/ant/state/packages.json",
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
  },
  expect = {
    success = true,
    events = { "listed" },
    resultCount = 1,
    resultName = "commons-lang:commons-lang",
    resultVersion = "2.6",
  }
}
