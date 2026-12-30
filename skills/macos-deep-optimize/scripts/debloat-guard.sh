#!/bin/bash
# com.panda.debloat-guard: macOS re-enables disabled labels at boot (SIP on),
# so re-disable the balanced debloat list at login and hourly. Reversible:
# launchctl enable gui/$UID/<label> + remove this agent.
UIDN=$(id -u)
LABELS="com.apple.ContextStoreAgent com.apple.SiriTTSTrainingAgent com.apple.analyticsagent com.apple.ap.adprivacyd com.apple.assistant_cdmd com.apple.assistant_service com.apple.assistantd com.apple.duetexpertd com.apple.geoanalyticsd com.apple.inputanalyticsd com.apple.intelligencecontextd com.apple.intelligenceflowd com.apple.intelligenceplatformd com.apple.intelligencetasksd com.apple.knowledge-agent com.apple.knowledgeconstructiond com.apple.mediaanalysisd com.apple.newsd com.apple.parsec-fbf com.apple.parsecd com.apple.photoanalysisd com.apple.siri.context.service com.apple.siriactionsd com.apple.siriappintentsd com.apple.siriinferenced com.apple.siriknowledged com.apple.sirittsd com.apple.siriusergroundingd com.apple.spotlightknowledged com.apple.spotlightknowledged.importer com.apple.spotlightknowledged.updater com.apple.suggestd com.apple.tipsd com.apple.visualintelligenced"
for l in $LABELS; do
  launchctl disable "gui/$UIDN/$l" 2>/dev/null
  launchctl bootout "gui/$UIDN/$l" 2>/dev/null
done
echo "$(date '+%F %T') debloat-guard applied $(echo $LABELS | wc -w | tr -d ' ') labels" >> "$HOME/.panda/debloat-guard.log"
