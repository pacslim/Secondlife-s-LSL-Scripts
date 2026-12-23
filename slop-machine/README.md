# Slop Machine

Touch it and it says a silly picture idea, or opens the [Fellowship of the Slop toolkit](https://pacslim.github.io/fellowship-of-the-slop-toolkit/). It is the in-world version of the slop machine on that website and reads the same list, so new ideas appear by themselves.

**Status:** the logic was tested in a simulation. The script has not been compiled or run in-world yet, so please [report any error](https://github.com/pacslim/Secondlife-s-LSL-Scripts/issues).

## Put it in-world
1. Rez a box, on land where you may run scripts.
2. In the Content tab, add a new script and replace its text with [Slop_Machine.lsl](Slop_Machine.lsl). Save.
3. Touch the box and choose Spin, Website or Lore.

**OpenSim:** the grid must allow scripts to open websites. Most do. If yours doesn't, ask the grid owner.

## Good to know
- It fetches the list from the website once a day at most. It sends nothing about you. As with every object that opens a website, the request itself carries the usual details of the object and its owner, which Second Life and OpenSim add.
- Ideas are said in local chat, so people nearby can enjoy them too.
- No key or account is needed.
