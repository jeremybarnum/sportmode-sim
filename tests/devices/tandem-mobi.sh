# Tandem Mobi (TandemKit, faketandem). How the Mobi keeps two controllers apart, and so why each line
# here: the device checklist's table "How each device keeps two controllers apart" (loop-notes,
# reference/SPORT_MODE_DEVICE_CHECKLIST.md).

not_run T24 "the Omnipod holding a command and answering a stale session count; the Mobi has neither. Its lost answer is settled by reading the bolus status (TandemKit settleUnansweredBolus): a Mobi test of it needs faketandem to drop an answer"
not_run T31 "the Omnipod's session count, saved late; the Mobi has none"
not_run T34 "a pod fault ended by Deactivate Pod; a Mobi has no pod to deactivate. A Mobi malfunction during a loan needs a test of its own"
not_run T35 "follows T34's deactivated pod"
not_run T19 "the phone tells that the watch bolused only from the pump's BolusPermissionChange records, which faketandem does not write"
not_run T33 "a take-back that only cancels the watch's temp leaves nothing the watch can tell from the Mobi's history: a design decision, open"

# What reached the pump, in faketandem's log.
PUMP_PROGRAM_WORDS='Handling (SetTempRateRequest|InitiateBolusRequest)'
PUMP_STOP_WORDS='Handling StopTempRateRequest'
# The driver's own line when it finds another controller, in the phone's system log.
DRIVER_OTHER_CONTROLLER='[other controller]'
# The phone reads the Mobi's total only at a pump sync, at most every 4.5 minutes (TandemKit's
# ensureCurrentPumpData), and its loop cycle after that comes at the next reading: up to 5.5 minutes.
PHONE_TOTAL_WAIT=420
