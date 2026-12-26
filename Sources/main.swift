import AppKit

let application = NSApplication.shared
let delegate = Deskpond()
application.setActivationPolicy(.accessory)
application.delegate = delegate
application.run()
