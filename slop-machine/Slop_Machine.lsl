// Slop Machine for Second Life and OpenSim
// Touch it for a picture idea from the Fellowship of the Slop toolkit.
// It reads the same list as the website, so new ideas appear by themselves.
// The grid itself adds the usual object and owner details to every web request.
// MIT licence, Milscap / WSFM. https://pacslim.github.io/fellowship-of-the-slop-toolkit/

string  SITE  = "https://pacslim.github.io/fellowship-of-the-slop-toolkit/";
integer FRESH = 86400;  // look for new ideas once a day at most
float   OPEN  = 60.0;   // the menu listens this many seconds

string  gIdeas;
integer gLoaded;
key     gRequest = NULL_KEY;
key     gWaiting = NULL_KEY;   // who is waiting for the list
integer gChannel;
integer gListen;

string pick(string reel)
{
    list words = llJson2List(llJsonGetValue(gIdeas, [reel]));
    return llList2String(words, (integer)llFrand((float)llGetListLength(words)));
}

spin()
{
    string who = pick("Who");
    string idea = llToUpper(llGetSubString(who, 0, 0)) + llGetSubString(who, 1, -1)
        + " " + pick("Does") + " " + pick("Where") + ". Style: " + pick("Style") + ".";
    llSetText("Slop Machine\n" + idea, <0.72, 0.96, 0.24>, 1.0);
    llSay(0, idea);
}

fetch()
{
    if (gRequest == NULL_KEY)
        gRequest = llHTTPRequest(SITE + "ai/slop-machine.json", [HTTP_METHOD, "GET", HTTP_BODY_MAXLENGTH, 8192], "");
}

menu(key who)
{
    if (gListen) llListenRemove(gListen);
    gChannel = -1000000 - (integer)llFrand(1000000.0);
    gListen = llListen(gChannel, "", who, "");
    llSetTimerEvent(OPEN);
    llDialog(who, "\nSlop till you drop!\n\nSpin: a fresh picture idea\nWebsite: tools, prompts and guides\nLore: the stories",
        ["Spin", "Website", "Lore"], gChannel);
}

default
{
    state_entry()
    {
        llSetText("Slop Machine\nTouch me", <0.72, 0.96, 0.24>, 1.0);
        fetch();
    }

    on_rez(integer start)
    {
        llResetScript();
    }

    touch_start(integer n)
    {
        menu(llDetectedKey(0));
    }

    listen(integer channel, string name, key who, string choice)
    {
        llSetTimerEvent(0.0);
        llListenRemove(gListen);
        gListen = 0;
        if (choice == "Website") llLoadURL(who, "Free tools for weird, wonderful AI art", SITE);
        else if (choice == "Lore") llLoadURL(who, "The lore of the Fellowship of the Slop", SITE + "lore.html");
        else if (choice == "Spin")
        {
            if (gIdeas != "") spin();
            else gWaiting = who;
            if (gIdeas == "" || llGetUnixTime() - gLoaded > FRESH) fetch();
        }
    }

    timer()
    {
        llSetTimerEvent(0.0);
        llListenRemove(gListen);
        gListen = 0;
    }

    http_response(key id, integer status, list meta, string body)
    {
        if (id != gRequest) return;
        gRequest = NULL_KEY;
        if (status == 200 && llJsonValueType(body, ["Style"]) == JSON_ARRAY)
        {
            gIdeas = body;
            gLoaded = llGetUnixTime();
            if (gWaiting != NULL_KEY) spin();
        }
        else if (gWaiting != NULL_KEY)
            llRegionSayTo(gWaiting, 0, "The Slop Machine can't reach the website right now. Try again in a minute.");
        gWaiting = NULL_KEY;
    }
}
