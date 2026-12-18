# Dana-i (DanaKit, the unified-pump-simulator's Dana). How the Dana keeps two controllers apart, and so
# why each line here: the device checklist's table "How each device keeps two controllers apart"
# (loop-notes, reference/SPORT_MODE_DEVICE_CHECKLIST.md).

not_run T24 "the Omnipod holding a command and answering a stale session count; the Dana has neither"
not_run T31 "the Omnipod's session count, saved late; the Dana has none"
not_run T34 "a pod fault ended by Deactivate Pod; a Dana has no pod to deactivate"
not_run T35 "follows T34's deactivated pod"
not_run T19 "telling that another controller used the pump: decided 12-18 (an app temp this controller did not set), not built yet in DanaKit"
not_run T30 "telling that another controller used the pump: decided 12-18 (an app temp this controller did not set), not built yet in DanaKit"
not_run T32 "telling that another controller used the pump: decided 12-18 (an app temp this controller did not set), not built yet in DanaKit"
not_run T33 "telling that another controller used the pump: decided 12-18 (an app temp this controller did not set), not built yet in DanaKit"

# What reached the pump, in the emulator's log.
PUMP_PROGRAM_WORDS='process(TempBasalStart|StartBolus)'
PUMP_STOP_WORDS='processTempBasalEnd'
# DanaKit opens a link for each command and reads the whole status first, about 1.5 s here, and a
# take-back makes four such links: the watch's temp ended 9.4 and 10.1 s after the tap (runs
# dana-20261218-011942, -012410).
TAKEBACK_TEMP_END=12
