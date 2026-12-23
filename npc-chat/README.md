# NPC chat for OpenSim

Say a character's name in local chat, or touch her, and she answers through an AI on your own PC. Her picture can change with her mood.

**Status:** the AI request was tested with KoboldCpp. The LSL script itself has not been run in-world yet, so please report any error.

**Where it works:** an OpenSim that runs on the same PC as the AI. It does not work in Second Life or on hosted grids, because their servers can't reach your PC.

## 1. Start the AI
Start [KoboldCpp](https://github.com/LostRuins/koboldcpp) with a model on port 5001. Ollama and LM Studio also work: change `LLM_URL` and `MODEL` at the top of the script.

## 2. Let OpenSim reach it
OpenSim blocks scripts from calling your own PC. Add this to `OpenSim.ini` and restart the region:

```ini
[Network]
    ; let scripts call the local AI, only this address and port
    OutboundDisallowForUserScriptsExcept = 127.0.0.1:5001
    ; optional: allow longer replies
    HttpBodyMaxLenMAX = 16384

[ScriptsHttpRequestModule]
    ; give a slow PC up to 60 seconds to answer
    RequestsTimeOut = 60000
```
If a `[Network]` section already exists, add the lines there.

## 3. Build the character
1. Rez a box and make it flat and upright, for example 1.75 x 0.02 x 1.75 m.
2. In the Content tab, add a new script with the text of `NPC_Chat.lsl`.
3. Add a notecard called exactly `persona`, with the text of one of the [notecards](notecards).
4. Optional: add textures named after moods, such as `neutral`, `joy` and `sadness`. The full list is in the script. Pictures are not included here.

She tells you when she is ready.

## 4. Talk
Say her name nearby ("hi Mira, what are you reading?") or touch her. She then hears you within 15 metres until you are quiet for 5 minutes.

| Message | What to do |
|---|---|
| `AI error 499` | Check the `OpenSim.ini` lines, restart the region and see if the AI is running |
| `HTTP request was refused` | Wait a moment: too many requests in a short time |
| `Add a notecard named "persona"` | Rename the notecard to exactly `persona` |

The five characters are adults from Milscap's story world Heartlight.
