import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.Commons

// The pet while it is out: one body and one mind, and a window on every monitor.
Scope {
  id: stage

  required property var pet
  readonly property alias flight: body
  signal ready()
  signal gone()

  Component.onCompleted: ready()

  PetFlight {
    id: body
    screens: Quickshell.screens
    covered: Hyprland.monitors.values.filter(function(m) { return m.activeWorkspace && m.activeWorkspace.hasFullscreen })
      .map(function(m) { return m.name })
    travel: stage.pet.travel
    roam: stage.pet.roam
    calm: Style.reduceMotion
    busy: stage.pet.mood !== "idle"
    out: stage.pet.out
    door: stage.pet.door
    petWidth: stage.pet.size
    onHereChanged: stage.pet.moveTo(here)
    onThrown: stage.pet.did("throw")
    onBareChanged: stage.pet.bare = bare
    onGone: stage.gone()
  }

  PetMind {
    id: nerves
    active: stage.pet.animation === "fluid"
    mood: body.bare ? "bare" : stage.pet.mood
    level: stage.pet.level
    speed: body.flying
    calm: Style.reduceMotion
    world: body
  }

  PetFlip {
    id: drawings
    active: stage.pet.animation === "frames"
    mood: body.bare ? "bare" : stage.pet.mood
    level: stage.pet.level
    speed: body.flying
    calm: Style.reduceMotion
  }

  Connections {
    target: stage.pet
    function onSeen(event) { body.seen(event) }
  }

  Variants {
    model: Quickshell.screens
    PetWindow {
      pet: stage.pet
      flight: body
      mind: nerves
      flip: drawings
    }
  }
}
