return {
  name = "ant info tracked dependency",
  fixtureRoot = "/tmp/opencode/ant-info-case",
  request = {
    action = "info",
    system = "ant",
    prompt = "commons-lang:commons-lang",
    flags = { "data-root=/tmp/opencode/ant-info-case/.reqpack-data/ant" },
  },
  fixtureDirs = {
    ".reqpack-data/ant",
    ".reqpack-data/ant/state",
    ".reqpack-data/ant/downloads",
    ".reqpack-data/ant/reports",
    ".reqpack-data/ant/workspace",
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
    {
      path = ".reqpack-data/ant/reports/resolve.xml",
      content = [[<ivy-report><dependencies><module organisation="commons-lang" name="commons-lang"><revision name="2.6" resolver="public" status="release" downloaded="true" searched="true"><caller organisation="reqpack" name="reqpack-ant-cache" callerrev="working"/><artifacts><artifact name="commons-lang" type="jar" ext="jar" size="284220"/></artifacts></revision></module></dependencies></ivy-report>]],
    },
  },
  fakeExec = {
    {
      match = "cat /tmp/opencode/ant-info-case/.reqpack-data/ant/state/packages.json",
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
      match = "cat /tmp/opencode/ant-info-case/.reqpack-data/ant/query/info/commons-lang_commons-lang.json",
      exitCode = 1,
      stdout = "",
      stderr = "cat: missing\n",
      success = false,
    },
    {
      match = "cat /tmp/opencode/ant-info-case/.reqpack-data/ant/query/info/commons-lang_commons-lang.json.ts",
      exitCode = 1,
      stdout = "",
      stderr = "cat: missing\n",
      success = false,
    },
    {
      match = "curl -fsSL -H 'Accept: application/json' 'https://search.maven.org/solrsearch/select?rows=1&wt=json&q=g%3A%22commons-lang%22%20AND%20a%3A%22commons-lang%22'",
      exitCode = 0,
      stdout = [[{"response":{"docs":[{"id":"commons-lang:commons-lang","g":"commons-lang","a":"commons-lang","latestVersion":"2.6","p":"jar"}]}}]],
      stderr = "",
      success = true,
    },
  },
  expect = {
    success = true,
    events = { "informed" },
    resultCount = 1,
    resultName = "commons-lang:commons-lang",
    resultVersion = "2.6",
  }
}
