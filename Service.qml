import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons as Commons

// One pet for the whole desktop, whichever bar called it. Holds the settings and
// runs bin/talk.py for each turn of the conversation; PetStage shows the result.
Item {
  id: root

  property var shell: null
  property var manifest: null

  readonly property string talk: Qt.resolvedUrl("bin/talk.py").toString().replace("file://", "")
  readonly property string voiceInstaller: Qt.resolvedUrl("bin/install-voice.sh").toString().replace("file://", "")

  property bool out: false          // called, and not sent home
  property var screen: null         // the monitor it is over
  property point door: Qt.point(0, 0) // the smiley it comes from, in global pixels
  readonly property bool travel: config.travel
  readonly property string lookingAt: mood === "look" ? glancedAt : ""
  property string glancedAt: ""

  property string mood: "idle"      // idle, listen, think, talk
  property real level: 0
  property string bubble: ""
  property string action: ""        // login-claude, login-codex or voice: the bubble's button
  property var agents: []
  signal seen(var event)           // the pointer moved, or the screen was scanned
  readonly property var stage: windowLoader.item // the PetStage, while the pet is out
  property string heard: ""         // what it understood, over the answer for as long as the balloon is up
  property var question: null       // { tool, detail } while the assistant waits for a yes
  property bool bare: false         // its mask is off, and then it says nothing at all
  onBareChanged: if (bare) { hush(); fade.stop(); bubble = ""; action = "" }
  property bool locked: false       // the bar says when the session is locked

  readonly property string petName: config.name
  readonly property string animation: config.animation === "frames" ? "frames" : "fluid"
  readonly property bool roam: config.roam
  readonly property bool look: config.look
  readonly property bool remarks: config.remarks
  readonly property int size: Math.max(120, Math.min(600, config.size))
  readonly property string agent: config.agent

  // The ten languages, in their own names. English comes first and fills any gap.
  readonly property var languages: [
    { id: "en", name: "English" }, { id: "pt-BR", name: "Português" }, { id: "es", name: "Español" },
    { id: "fr", name: "Français" }, { id: "de", name: "Deutsch" }, { id: "it", name: "Italiano" },
    { id: "nl", name: "Nederlands" }, { id: "pl", name: "Polski" }, { id: "ru", name: "Русский" }, { id: "tr", name: "Türkçe" }]
  readonly property string languageChoice: config.language
  function languageName(id) { return languages.filter(function(l) { return l.id === id })[0]?.name || id }
  // Omarchy's own language unless one was picked, and English when it isn't among the ten.
  readonly property string language: known(config.language) || known(Commons.I18n.language) || "en"
  property string voiceLanguage: "en"
  property bool voiceAgain: false  // the voice is there, but isn't the pinned file
  function known(code) {
    var base = String(code).split("-")[0]
    for (var i = 0; i < languages.length; i++)
      if (languages[i].id === code || languages[i].id.split("-")[0] === base) return languages[i].id
    return ""
  }

  Commons.WatchedFile { id: english; path: Qt.resolvedUrl("i18n/en.json").toString().replace("file://", "") }
  Commons.WatchedFile { id: chosen; path: Qt.resolvedUrl("i18n/" + root.language + ".json").toString().replace("file://", "") }
  function catalog(text) { try { return JSON.parse(text || "{}") } catch (e) { return ({}) } }
  readonly property var strings: Object.assign({}, catalog(english.text), catalog(chosen.text))
  function t(key) { return strings[key] || key }

  FileView {
    id: file
    path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/omarchy-pet/config.json"
    watchChanges: true
    onFileChanged: reload()
    printErrors: false
    // bin/talk.py reads the same file; it documents the fields the pet itself ignores.
    adapter: JsonAdapter {
      id: config
      property string name: "Shoggy"
      property string language: "auto"
      property string animation: "fluid"
      property bool roam: true
      property int size: 250
      // Off until someone turns it on. It covers everything that takes a picture of the screen,
      // and works only while the pet is out: the eyes' search, and the remarks, whose topic
      // (never the picture) goes to the assistant.
      property bool travel: true         // flies to the other monitors by itself
      property bool look: false
      property bool eyes: true
      property int eyesSeconds: 60
      property int lookMinutes: 25
      property bool remarks: true        // a word about what the user does, from bin/notice.py
      property string remarksBy: "assistant" // or book: only the ready lines, nothing leaves the computer
      property int remarkMinutes: 12     // at least this long between two things nobody asked for
      property var lookSkip: null
      property string agent: "auto"
      property string model: ""
      property var command: []
      property var hear: []
      property string folder: ""
      property string voice: ""
      property real speed: 1.0
      property string effect: "strange"  // or none
      property string mic: ""
      property string instructions: ""
    }
  }

  function set(key, value) {
    config[key] = value
    Quickshell.execDetached(["mkdir", "-p", file.path.replace(/\/[^\/]*$/, "")])
    saving.restart()
  }
  Timer { id: saving; interval: 80; onTriggered: file.writeAdapter() }

  function call(onScreen, from) {
    screen = onScreen
    door = Qt.point(onScreen.x + from.x, onScreen.y + from.y)
    out = true
    glances.failed = false
    lastWord = Date.now()
    glances.plan()
    hello.restart()
    findAgents.running = true
  }
  // Only once it is all there.
  Timer { id: hello; interval: 2400; onTriggered: if (root.mood === "idle" && !root.bubble) root.say(root.t("bubble.hello"), "", 4000) }
  function moveTo(name) {
    var on = Quickshell.screens.filter(function(s) { return s.name === name })[0]
    if (on) screen = on
  }
  function leave() {
    hush()
    bubble = ""
    out = false
    hello.stop()
  }
  function toggle(onScreen, from) { out ? leave() : call(onScreen, from) }

  function say(text, button, ms) {
    if (bare) return
    bubble = text
    action = button || ""
    fade.stop()
    if (ms) { fade.interval = ms; fade.restart() }
  }
  onBubbleChanged: if (!bubble) heard = ""
  Timer { id: fade; onTriggered: { root.bubble = ""; root.action = "" } }

  // The click on the pet: talk, send what was said, or cut it off.
  function poke() {
    if (!out || question || bare) return
    if (mood === "listen") turn.write("stop\n")
    else if (mood === "think" || mood === "look") hush()
    else {
      var interrupted = mood === "talk"
      hush()
      if (interrupted) again.restart()
      else start()
    }
  }
  Timer { id: again; interval: 120; onTriggered: root.start() }

  function start() { run(["turn"]) }
  function run(args) {
    if (bare) return
    if (args[0] === "glance") glancedAt = args[1]
    if (turn.running) { again.restart(); return }
    if (args[0] !== "turn") lastAsk = Date.now()
    turn.glancing = args[0] === "glance"
    heard = ""
    turn.command = ["/usr/bin/python3", "-I", talk].concat(args)
    turn.failed = false
    turn.answer = ""
    turn.hint = ""
    turn.running = true
  }
  function hush() {
    again.stop()
    if (turn.running) turn.running = false
    question = null
    mood = "idle"
    level = 0
    if (!fade.running) bubble = ""
  }

  Process {
    id: turn
    property bool failed: false
    property string answer: ""
    property string hint: ""
    property bool glancing: false
    stdinEnabled: true
    environment: ({ PET_LANGUAGE: root.language })
    stdout: SplitParser {
      onRead: function(line) {
        var event
        try { event = JSON.parse(line) } catch (e) { return }
        if (turn.running && root.out && !root.bare) root.handle(event)
      }
    }
    onExited: {
      root.level = 0
      root.mood = "idle"
      root.question = null
      glances.plan()
      if (turn.hint) root.say(turn.answer || root.t("error.unknown"), turn.hint, 20000)
      else if (!turn.failed && turn.answer) root.say(turn.answer, "", Math.min(25000, 5000 + 50 * (turn.answer.length + root.heard.length)))
    }
  }

  function handle(event) {
    switch (event.e) {
    case "listen": mood = "listen"; say(t("bubble.listening")); break
    case "level": level = Math.max(0, Math.min(1, Number(event.v) || 0)); break
    case "think": mood = "think"; level = 0; say(t("bubble.thinking")); break
    case "heard": heard = String(event.text).slice(0, 400); say(t("bubble.thinking")); break
    case "text": lastWord = Date.now(); turn.answer = String(event.text).slice(0, 4000); say(turn.answer); break
    case "speak": mood = "talk"; break
    case "quiet": mood = "idle"; level = 0; break
    case "look": mood = "look"; say(t("bubble.looking")); break
    case "confirm": question = { tool: String(event.tool), detail: String(event.detail) }; say(question.tool + "\n" + question.detail, "confirm"); break
    case "confirmed": question = null; say(t("bubble.thinking")); break
    case "error":
      if (event.code === "no-voice") {
        turn.hint = "voice"
        voiceLanguage = known(event.lang) || language
        voiceAgain = event.again === true
        break
      }
      turn.failed = true
      if (turn.glancing) glances.failed = true
      level = 0
      mood = "idle"
      var name = "error." + String(event.code), text = t(name)
      say(text === name ? t("error.unknown") : text, String(event.code).indexOf("login-") === 0 ? event.code : "", 9000)
    }
  }

  function answer(yes) {
    if (question && turn.running) turn.write(yes ? "yes\n" : "no\n")
    question = null
  }

  // Every now and then it looks at the monitor it is on and says what it thinks.
  Timer {
    id: glances
    property bool failed: false  // no account or no way to look: wait for the next call
    function plan() {
      interval = Math.max(2, config.lookMinutes) * 60000 * (0.5 + Math.random())
      if (running) restart()
    }
    running: root.out && root.look && !root.locked && !failed
    repeat: true
    interval: 600000
    onTriggered: if (root.free()) root.run(["glance", root.screen.name])
  }

  // --- remarks: rare, and about something that just happened -------------------
  property real lastWord: 0         // when it last said anything, or was talked to
  property real lastAsk: 0          // when the assistant was last asked for a remark: a "pass" costs tokens too
  property real lastDeed: 0
  property real lastSilence: 0
  function free() {
    return out && !bare && !locked && mood === "idle" && !turn.running && !bubble && !!screen
      && Date.now() - Math.max(lastWord, lastAsk) > Math.max(1, config.remarkMinutes) * 60000
      && !!stage && stage.flight.covered.indexOf(screen.name) < 0
  }
  function did(what) {
    lastDeed = Date.now()
    if (!config.remarks || !free() || deed.running) return
    deed.what = what
    deed.restart()
  }
  // A beat after the fact, so it seems to have thought about it.
  Timer { id: deed; property string what; interval: 1400; onTriggered: if (root.free()) root.run(["remark", what]) }
  Process {
    running: root.out && !root.locked && config.remarks
    command: ["/usr/bin/python3", "-I", Qt.resolvedUrl("bin/notice.py").toString().replace("file://", "")]
    stdout: SplitParser {
      onRead: function(line) {
        try { var event = JSON.parse(line) } catch (e) { return }
        if (event.e === "did" && /^[a-z]+$/.test(event.id)) root.did(event.id)
      }
    }
  }
  onLockedChanged: if (!locked && out && Math.random() < 0.5) did("unlock")
  // Quiet for long while someone is there: once a day it says so.
  Timer {
    running: root.out && !root.locked && config.remarks
    interval: 300000
    repeat: true
    onTriggered: {
      var now = Date.now()
      if (now - root.lastWord > 5400000 && now - root.lastDeed < 300000 && now - root.lastSilence > 72000000) {
        root.lastSilence = now
        root.did("silence")
      }
    }
  }

  function act() {
    var command = action === "voice" ? "bash " + Commons.Util.shellQuote(voiceInstaller) + " " + voiceLanguage
      : action === "login-claude" ? "python3 -I " + Commons.Util.shellQuote(talk) + " login claude"
      : action === "login-codex" ? "python3 -I " + Commons.Util.shellQuote(talk) + " login codex" : ""
    if (command) Quickshell.execDetached(["omarchy-launch-floating-terminal-with-presentation", command])
    say("", "")
  }

  onScreenChanged: if (screen && eyes.running) eyes.write(screen.name + "\n")
  Process {
    id: eyes
    stdinEnabled: true
    onStarted: if (root.screen) write(root.screen.name + "\n")
    running: root.out && !root.locked && !!root.screen && root.animation === "fluid"
    command: ["/usr/bin/python3", "-I", Qt.resolvedUrl("bin/eyes.py").toString().replace("file://", ""),
              config.eyes && root.look ? String(config.eyesSeconds) : "never"]
    stdout: SplitParser {
      onRead: function(line) { try { root.seen(JSON.parse(line)) } catch (e) {} }
    }
  }

  function forget() { Quickshell.execDetached(["/usr/bin/python3", "-I", talk, "forget"]) }

  Process {
    id: findAgents
    command: ["/usr/bin/python3", "-I", root.talk, "agents"]
    stdout: StdioCollector {
      onStreamFinished: { try { root.agents = JSON.parse(text) } catch (e) { root.agents = [] } }
    }
  }
  function refreshAgents() { findAgents.running = true }

  // omarchy-shell rocha.pet toggle | talk, for a key binding.
  IpcHandler {
    target: "rocha.pet"
    function toggle(): void {
      var monitor = Hyprland.focusedMonitor
      var screens = Quickshell.screens.filter(function(s) { return monitor && s.name === monitor.name })
      var on = screens[0] || Quickshell.screens[0]
      root.toggle(on, Qt.point(on.width - 200, 12))
    }
    function talk(): void { if (!root.out) toggle(); root.poke() }
    function glance(): void { if (root.out && root.look && !root.locked && root.mood === "idle") root.run(["glance", root.screen.name]) }
    function mood(): string { return root.out ? root.mood : "home" }
  }

  LazyLoader {
    active: root.out || lingering
    property bool lingering: false
    id: windowLoader
    component: PetStage {
      pet: root
      onReady: windowLoader.lingering = true
      onGone: { windowLoader.lingering = false; root.bare = false }
    }
  }
}
