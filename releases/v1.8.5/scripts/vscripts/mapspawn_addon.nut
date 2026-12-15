// Bot Brain entry point.
// Uses mapspawn_addon.nut instead of director_base_addon.nut so it does not
// take over the director_base hook used by other addons.
if (!("BotBrain" in getroottable()))
{
	IncludeScript("bot_brain");
}
else if (typeof(BotBrain) == "table" && ("EnsureStarted" in BotBrain))
{
	BotBrain.EnsureStarted();
}
