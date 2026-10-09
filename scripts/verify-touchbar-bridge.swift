import Foundation

let center = DistributedNotificationCenter.default()
var states = 0
var acknowledgments = 0
let stateObserver = center.addObserver(forName: .init("local.worktime.state"), object: nil, queue: .main) { notification in
    guard let info = notification.userInfo,
          let morning = info["morning"] as? String,
          let afternoon = info["afternoon"] as? String,
          morning.count == 8, afternoon.count == 8,
          let progress = info["morningProgress"] as? Double,
          progress >= 0, progress <= 1 else { return }
    states += 1
}
let hostObserver = center.addObserver(forName: .init("local.worktime.quotaHost"), object: nil, queue: .main) { _ in
    acknowledgments += 1
}
RunLoop.main.run(until: Date().addingTimeInterval(6))
center.removeObserver(stateObserver)
center.removeObserver(hostObserver)
print("WorkTime updates: \(states); Quota host acknowledgments: \(acknowledgments)")
if states < 2 || acknowledgments < 2 { exit(1) }
