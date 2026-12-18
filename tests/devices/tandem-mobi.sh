# Tandem Mobi (TandemKit, faketandem). How the Mobi keeps two controllers apart, and so why each line
# here: the device checklist's table "How each device keeps two controllers apart" (loop-notes,
# reference/SPORT_MODE_DEVICE_CHECKLIST.md).

not_run T24 "the Omnipod holding a command and answering a stale session count; the Mobi has neither. Its lost answer is settled by reading the bolus status (TandemKit settleUnansweredBolus): a Mobi test of it needs faketandem to drop an answer"
not_run T31 "the Omnipod's session count, saved late; the Mobi has none"
not_run T34 "a pod fault ended by Deactivate Pod; a Mobi has no pod to deactivate. A Mobi malfunction during a loan needs a test of its own"
not_run T35 "follows T34's deactivated pod"

# What reached the pump, in faketandem's log.
PUMP_PROGRAM_WORDS='Handling (SetTempRateRequest|InitiateBolusRequest)'
PUMP_STOP_WORDS='Handling StopTempRateRequest'
# The driver's own line when it finds another controller, in the phone's system log.
DRIVER_OTHER_CONTROLLER='[other controller]'
# The phone reads the Mobi's total only at a pump sync, at most every 4.5 minutes (TandemKit's
# ensureCurrentPumpData), and its loop cycle after that comes at the next reading: up to 5.5 minutes.
PHONE_TOTAL_WAIT=420
# The borrower keeps the pump's one link through its own bolus (TandemKit holdsLinkForBolus), so the phone's
# Take Back finds no link rather than reading the bolus: refused all the same, the loan unchanged.
TAKEBACK_DURING_WATCH_BOLUS='take-back refused: no pod link after'
