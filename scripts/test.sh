#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
mkdir -p .build/ModuleCache
swiftc -module-cache-path "$PWD/.build/ModuleCache" Sources/WorkTime/Schedule.swift Sources/WorkTime/DisplayMessages.swift Sources/WorkTime/WorkdaySettings.swift Sources/WorkTime/CalendarDayRule.swift Tests/WorkTimeTests/ScheduleTests.swift -o .build/schedule-tests
.build/schedule-tests
