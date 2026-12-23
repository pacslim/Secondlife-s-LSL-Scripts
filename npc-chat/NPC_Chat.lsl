// ===================================================================
//  NPC chat for OpenSim (LSL)
//  A character in a prim who chats in local chat through a LOCAL AI:
//  KoboldCpp, Ollama or LM Studio (any OpenAI-compatible server).
//
//  Put in the prim's Content:
//    - this script
//    - a notecard named "persona"  (line 1 full name, line 2 short name,
//      following lines = her character description; see notecards/)
//    - optional: textures named after emotions (neutral, joy, love, ...)
//      -> her picture changes with her mood
//
//  Talk to her: say her short name in local chat nearby (e.g. "hi Mira"),
//  or touch her. While she talks with you, she hears everything you say
//  within range until you go quiet for a few minutes.
//
//  OpenSim must allow scripts to reach 127.0.0.1:5001 - see README.md.
//  All characters are adults; romance is consensual.
// ===================================================================

string  LLM_URL      = "http://127.0.0.1:5001/v1/chat/completions"; // KoboldCpp. Ollama: http://127.0.0.1:11434/v1/chat/completions
string  MODEL        = "local";     // Ollama / LM Studio: your model name, e.g. "llama3.1"
integer MAX_TOKENS   = 150;         // reply length; short = fast on a CPU (unfinished endings are trimmed)
integer BODY_MAX     = 4096;        // max reply bytes accepted (see HttpBodyMaxLenMAX in README)
float   HEAR_RANGE   = 15.0;        // metres
integer IDLE_SECONDS = 300;         // stop following a conversation after this much silence
integer MAX_HISTORY  = 8;           // remembered lines (yours + hers), keeps prompts short
string  PERSONA_CARD = "persona";

list EMOTIONS = ["neutral", "joy", "love", "desire", "embarrassment", "nervousness",
                 "surprise", "sadness", "anger", "curiosity", "amusement", "excitement"];
// [keyword, emotion] pairs; specific feelings first, broad ones last
list EMO_WORDS = ["teas", "amusement", "wink", "amusement", "smirk", "amusement", "playful", "amusement",
                  "blush", "embarrassment", "shy", "embarrassment", "fluster", "embarrassment",
                  "flirt", "desire", "sultry", "desire", "curio", "curiosity", "interest", "curiosity",
                  "nerv", "nervousness", "worr", "nervousness", "anxi", "nervousness",
                  "surpris", "surprise", "shock", "surprise", "sad", "sadness", "lonel", "sadness",
                  "angr", "anger", "annoy", "anger", "pout", "anger", "jealous", "anger",
                  "excit", "excitement", "eager", "excitement", "tender", "love", "warm", "love", "fond", "love",
                  "happ", "joy", "smil", "joy", "cheer", "joy", "laugh", "joy"];

string  gFullName = "";
string  gCallName = "";
string  gSystem   = "";
key     gNoteReq  = NULL_KEY;
integer gNoteLine = 0;
key     gPartner  = NULL_KEY;
string  gPartnerName = "";
integer gLastHeard = 0;
key     gHttp     = NULL_KEY;
string  gAsked    = "";
list    gHistory  = [];             // ["user", text, "assistant", text, ...]
integer gReady    = FALSE;

// ---------------------------------------------------------------- helpers
string esc(string s)
{   // JSON string with quotes and escapes
    s = llDumpList2String(llParseStringKeepNulls(s, ["\\"], []), "\\\\");
    s = llDumpList2String(llParseStringKeepNulls(s, ["\""], []), "\\\"");
    s = llDumpList2String(llParseStringKeepNulls(s, ["\n"], []), "\\n");
    s = llDumpList2String(llParseStringKeepNulls(s, ["\t"], []), " ");
    return "\"" + s + "\"";
}

string firstName(string name)
{
    return llList2String(llParseString2List(name, [" ", "."], []), 0);
}

string emotionFor(string tag)
{
    tag = llToLower(tag);
    integer i;
    integer n = llGetListLength(EMOTIONS);
    for (i = 0; i < n; ++i)
        if (llSubStringIndex(tag, llList2String(EMOTIONS, i)) != -1) return llList2String(EMOTIONS, i);
    n = llGetListLength(EMO_WORDS);
    for (i = 0; i < n; i += 2)
        if (llSubStringIndex(tag, llList2String(EMO_WORDS, i)) != -1) return llList2String(EMO_WORDS, i + 1);
    return "neutral";
}

string trimUnfinished(string s)
{   // a reply that hit MAX_TOKENS stops mid-sentence: cut it back to its last full sentence
    s = llStringTrim(s, STRING_TRIM);
    integer n = llStringLength(s);
    if (n == 0) return s;
    if (llSubStringIndex(".!?\"*)~'", llGetSubString(s, -1, -1)) != -1) return s;
    integer best = -1;
    integer i;
    for (i = 0; i < n - 1; ++i)
    {
        string c = llGetSubString(s, i, i);
        if (c == "." || c == "!" || c == "?")
        {
            integer j = i + 1;
            while (j < n && llSubStringIndex("\"*')!?.", llGetSubString(s, j, j)) != -1) ++j;
            if (j >= n) best = j;
            else if (llGetSubString(s, j, j) == " " || llGetSubString(s, j, j) == "\n") best = j;
        }
    }
    if (best < 0) return s + "...";
    return llStringTrim(llGetSubString(s, 0, best - 1), STRING_TRIM);
}

showEmotion(string emo)
{
    if (llGetInventoryType(emo) == INVENTORY_TEXTURE) llSetTexture(emo, ALL_SIDES);
}

updateText()
{
    string status = "\n(say \"" + gCallName + "\" or touch to talk)";
    if (gHttp != NULL_KEY) status = "\n(thinking...)";
    else if (gPartner != NULL_KEY) status = "\n(talking with " + gPartnerName + ")";
    llSetText(gFullName + status, <1.0, 0.9, 0.8>, 1.0);
}

speak(string text)
{   // local chat lines are limited to about 1000 bytes
    while (llStringLength(text) > 0)
    {
        llSay(0, llGetSubString(text, 0, 899));
        text = llDeleteSubString(text, 0, 899);
    }
}

ask(string speaker, string msg)
{
    if (gHttp != NULL_KEY)
    {
        llRegionSayTo(gPartner, 0, "(" + gCallName + " is still thinking...)");
        return;
    }
    string msgs = "{\"role\":\"system\",\"content\":" + esc(gSystem + "You are talking with " + speaker + " in local chat.") + "}";
    integer i;
    integer n = llGetListLength(gHistory);
    for (i = 0; i < n; i += 2)
        msgs += ",{\"role\":" + esc(llList2String(gHistory, i)) + ",\"content\":" + esc(llList2String(gHistory, i + 1)) + "}";
    gAsked = speaker + ": " + msg;
    msgs += ",{\"role\":\"user\",\"content\":" + esc(gAsked) + "}";
    string body = "{\"model\":" + esc(MODEL) + ",\"max_tokens\":" + (string)MAX_TOKENS
                + ",\"temperature\":0.8,\"messages\":[" + msgs + "]}";
    gHttp = llHTTPRequest(LLM_URL, [HTTP_METHOD, "POST", HTTP_MIMETYPE, "application/json",
                                    HTTP_BODY_MAXLENGTH, BODY_MAX, HTTP_VERIFY_CERT, FALSE], body);
    if (gHttp == NULL_KEY) llOwnerSay("The HTTP request was refused (too many requests?). Try again in a moment.");
    updateText();
}

// ---------------------------------------------------------------- events
default
{
    state_entry()
    {
        llSetText("", ZERO_VECTOR, 0.0);
        if (llGetInventoryType(PERSONA_CARD) != INVENTORY_NOTECARD)
        {
            llOwnerSay("Add a notecard named \"" + PERSONA_CARD + "\" (see notecards/ in the Heartlight package).");
            return;
        }
        gNoteLine = 0;
        gNoteReq = llGetNotecardLine(PERSONA_CARD, gNoteLine);
    }

    dataserver(key query, string data)
    {
        if (query != gNoteReq) return;
        if (data == EOF)
        {
            if (gCallName == "") gCallName = firstName(gFullName);
            gReady = TRUE;
            llSetObjectName(gFullName);
            showEmotion("neutral");
            updateText();
            llListen(0, "", NULL_KEY, "");
            llOwnerSay(gFullName + " is ready. Say \"" + gCallName + "\" nearby or touch her to talk.");
            return;
        }
        if (gNoteLine == 0) gFullName = llStringTrim(data, STRING_TRIM);
        else if (gNoteLine == 1) gCallName = llStringTrim(data, STRING_TRIM);
        else if (llStringTrim(data, STRING_TRIM) != "") gSystem += llStringTrim(data, STRING_TRIM) + " ";
        ++gNoteLine;
        gNoteReq = llGetNotecardLine(PERSONA_CARD, gNoteLine);
    }

    touch_start(integer total)
    {
        if (!gReady) return;
        gPartner = llDetectedKey(0);
        gPartnerName = firstName(llDetectedName(0));
        gLastHeard = llGetUnixTime();
        llSetTimerEvent(30.0);
        ask(gPartnerName, "*walks up to you and says hello*");
    }

    listen(integer channel, string name, key id, string msg)
    {
        if (!gReady) return;
        if (llGetAgentSize(id) == ZERO_VECTOR) return;            // avatars only, never objects
        vector where = llList2Vector(llGetObjectDetails(id, [OBJECT_POS]), 0);
        if (llVecDist(where, llGetPos()) > HEAR_RANGE) return;
        integer called = llSubStringIndex(llToLower(msg), llToLower(gCallName)) != -1;
        if (id != gPartner && !called) return;
        gPartner = id;
        gPartnerName = firstName(name);
        gLastHeard = llGetUnixTime();
        llSetTimerEvent(30.0);
        ask(gPartnerName, msg);
    }

    http_response(key id, integer status, list meta, string body)
    {
        if (id != gHttp) return;
        gHttp = NULL_KEY;
        updateText();
        if (status != 200)
        {
            llOwnerSay("AI error " + (string)status + ": " + llGetSubString(body, 0, 200)
                       + "\nIs KoboldCpp running, and is 127.0.0.1:5001 allowed in OpenSim.ini? (see README)");
            speak("*" + gCallName + " seems lost in thought for a moment.*");
            return;
        }
        string reply = llJsonGetValue(body, ["choices", 0, "message", "content"]);
        if (reply == JSON_INVALID || reply == JSON_NULL || reply == "")
        {
            llOwnerSay("Unexpected AI reply: " + llGetSubString(body, 0, 200));
            return;
        }
        reply = llStringTrim(reply, STRING_TRIM);
        string emo = "neutral";
        if (llGetSubString(reply, 0, 0) == "[")
        {
            integer close = llSubStringIndex(reply, "]");
            if (close > 0 && close < 40)
            {
                emo = emotionFor(llGetSubString(reply, 1, close - 1));
                reply = llStringTrim(llDeleteSubString(reply, 0, close), STRING_TRIM);
            }
        }
        reply = trimUnfinished(reply);
        showEmotion(emo);
        gHistory += ["user", gAsked, "assistant", reply];
        while (llGetListLength(gHistory) > MAX_HISTORY * 2) gHistory = llDeleteSubList(gHistory, 0, 1);
        speak(reply);
    }

    timer()
    {
        if (gPartner != NULL_KEY && llGetUnixTime() - gLastHeard > IDLE_SECONDS)
        {
            speak("*" + gCallName + " smiles and goes back to what she was doing.*");
            gPartner = NULL_KEY;
            gPartnerName = "";
            gHistory = [];
            showEmotion("neutral");
            llSetTimerEvent(0.0);
            updateText();
        }
    }

    changed(integer change)
    {
        if (change & CHANGED_INVENTORY) llResetScript();   // new notecard or textures
    }

    on_rez(integer param)
    {
        llResetScript();
    }
}
