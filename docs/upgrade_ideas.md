# Upgrade Ideas

The goal of these changes is to modernize healium. it hasnt changed much over the decades and its a great addon and i do not want to change any of those features but rather upgrade and add on to them.


## UI Updates
the addon currently does not support changing the width of the health bars, it only allows changing the overall size of the addon window

### Proposed changes
- add an option to change the width of the health bars in the settings
- add theme support (not theme as in colors but theme as in how ellesmere ui allows for the flat view, classic view, retail view and forever view)
    - this is to allow a uniform look with the ellesmere ui addon
    - use the /Users/issachar/dev/WhisperInfo addon for example of this themeing
    - have helium have its own seperate settings window and the setting under addons should just be a button to open that window
- addon button on minimap should go into ellesmere minimap addon button drawer (like WhisperInfo)
    - we should be able open the settings window from the addon button
- settings should allow the mana to be shown as a horizontal bar  instead of just vertically (current functionality)
    - height of health and mana bars should be configureable independently

## buff changes
this is a niche ask but for priest when we put Power Word: Shield on an ally, it also debuffs them with weakened soul. the addon currently displays the buff and how long it last to the left of the health bar but if the buff comes off and they still have the weakened soul debuff, i still cant cast Power Word: Shield

### proposed change
- keep showing the Power Word: Shield buff as it does now
- if Power Word: Shield falls off party member and the debuff weaken soul is still on the party memeber, display weaken soul until it falls off.

## Mana Management
If we can see the mana level of the user, if it falls below 20% we should warn the party in party chat that mana is low

### proposed changes
- If users mana falls below cetain threshhold send following copy to party chat
    - 20% 
        - Mana getting low: {percent of current mana} | {current_mana} / {max_Mana}
    - 10%
        - OOM - Don't pull, I need to drink! {percent of current mana} | {current_mana} / {max_Mana}