local addonName, ns = ...

-- Another player's spellbook is private. Forever coverage requires an observed
-- aura attributed to the provider before offering their buff as a reminder.
-- auraIDs lists every rank, and every rank of the group version.
ns.PARTY_BUFFS = {
    DRUID = {
        { spellID = 1126, auraID = 1126, auraIDs = { 1126, 5232, 6756, 5234, 8907, 9884, 9885, 26990, 48469, 21849, 21850 }, label = "Mark of the Wild", icon = 136078 },
    },
    MAGE = {
        { spellID = 1459, auraID = 1459, auraIDs = { 1459, 1460, 1461, 10156, 10157, 23028 }, label = "Arcane Intellect", icon = 135932 },
    },
    PALADIN = {
        { spellID = 19740, auraID = 19740, auraIDs = { 19740, 19834, 19835, 19836, 19837, 19838, 25291, 25782, 25916 }, label = "Blessing of Might", icon = 135906 },
        { spellID = 19742, auraID = 19742, auraIDs = { 19742, 19850, 19852, 19853, 19854, 25290, 25894, 25918 }, label = "Blessing of Wisdom", icon = 135970 },
        { spellID = 20217, auraID = 20217, auraIDs = { 20217, 25898 }, label = "Blessing of Kings", icon = 135995 },
    },
    PRIEST = {
        { spellID = 1243, auraID = 1243, auraIDs = { 1243, 1244, 1245, 2791, 10937, 10938, 21562, 21564 }, label = "Power Word: Fortitude", icon = 135987 },
    },
    WARLOCK = {
        { spellID = 6307, auraID = 6307, label = "Blood Pact", icon = 136185, pet = true },
    },
}
