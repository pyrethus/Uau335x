# TL;DR: Why Uau335x Exists

This is the opinionated file. `README.md` is the suit-and-tie version; this one is allowed to keep its sleeves rolled up.

Uau335x comes from a simple irritation: modified clients are often discussed as if the whole category is one moral bucket. That is too blunt. A modified client can absolutely be used for garbage behavior: botting, hidden advantages, rule evasion, and all the other things that make server operators reach for the coffee with both hands. That history is real.

But a modified client can also be accessibility work. It can be preservation. It can be debugging. It can be addon/runtime experimentation. It can be a private server community saying, "we run this world, we know our rules, and we want the old client to be less of a fossil."

Uau335x belongs there. It is meant to be visible, auditable, and boring in the places where boring is a compliment.

## The tiny thesis

The whole thing compresses down to this:

> If information must stay secret, do not send it yet. If the client receives it, assume the client can inspect it. If an action matters, validate it on the server.

Clients cannot use information they do not have. That sounds almost too obvious to write down, which is usually a sign that it is load-bearing.

A client renders the world. It cleans things up for humans. It filters, labels, sorts, colors, caches, predicts, animates, and occasionally invents a UI panel that only its author can love. That is all normal client work. The line is crossed when the client is treated as the keeper of truth. In an MMO, truth lives on the service side, or eventually someone has a very bad weekend.

## The bad reputation is earned, but incomplete

I do not want to pretend people are paranoid for distrusting modified clients. Plenty of bad tooling has worn that jacket. Players have used client modifications to automate, to peek, to hide, to gain private advantage, and then to act surprised when nobody liked it. We do not need folklore here; every MMO community has scars.

The mistake is letting those scars become the whole definition. A modified client is not automatically a cheat client any more than a compiler is automatically malware because malware was compiled once. The useful question is what the change does, who knows about it, whether the community permits it, and whether the server remains authoritative.

That is the lane Uau335x tries to stay in. If a server says modified clients are not allowed, that is the end of the discussion for that server. The interesting work happens in communities that choose to allow this kind of thing openly, or in local research where nobody else's game is affected.

## The server owns the truth

An MMO is a distributed system wearing fantasy armor.

The client is near the player, so it has to feel good. The server is near the truth, so it has to be boringly correct. Movement, combat, inventory, cooldowns, persistence, visibility, permissions, policy: these are server-shaped problems. The client can propose, display, and help. The server decides.

This is not only about stopping abuse. It is also about having an architecture that can survive curiosity. People will inspect clients. People will build tools. People will notice what the software knows. If the design only works while the client politely refuses to look at its own state, the foundation is already soft.

A server-authoritative design is not glamorous. Good. Glamour is overrated in consistency models.

## Once it crossed the wire, it is not a great secret

If the server sends information to the client, that information should be considered observable by the client. Maybe the stock UI does not show it. Maybe Lua cannot ask for it directly. Maybe it is packed into some weird little structure with a name only Ghidra could love. Still: it arrived.

That does not mean every received fact belongs on screen. Good clients hide information all the time for pacing, usability, aesthetics, encounter design, and the noble goal of not turning the UI into a spreadsheet wearing boots. Presentation is allowed to be selective. It has to be.

The fragile move is relying on presentation as the security boundary. Hiding something in the UI is a design choice. Not sending it yet is a security choice. Those two can look similar from far away, but they age very differently.

Uau335x leans into that distinction. Let the client refine the information model it has. Let addons inspect and present useful state where the community allows that. Keep meaningful action, permission, and consequence on the server.

## Old clients came from a different world

The 3.3.5a client is old enough to have opinions about your monitor. It was built in a different era: different bandwidth assumptions, different machines, different addon culture, different threat models, and a different sense of how much trust could live in a local process.

Some of the original restrictions were perfectly reasonable. Some were broad gates that caught several problems at once. Some were product decisions. Some were pragmatic defenses. Some were just what the architecture made convenient at the time.

None of this needs a victory lap over old engineering. Old systems are usually full of compromises made by people who had less information, less time, and worse tools than we do now. The useful part is that we get to learn from them.

If something is really server policy, enforce it on the server. If something is really action validity, validate it on the server. If something is really information secrecy, hold the information back until it is not secret anymore. Client-side restrictions may still help shape the experience, but they are not the root of authority.

## The uncomfortable counterargument

One might reasonably object that the clean model is not always available. Sometimes a client receives information before it is meant to be directly user-visible because the game would feel worse otherwise. Latency, prediction, interpolation, animation, nameplate preparation, area loading, combat responsiveness, and old architectural constraints all push in that direction. Anyone who has worked around an aging MMO client knows that the neat design is not always the one you get to ship.

When that happens, the interesting question moves from purity to tradeoff. How sensitive is the information? How early does the client need it? Is there a cheaper representation that preserves responsiveness without leaking as much? Can the server delay it, blur it, quantize it, or make it useful only once the player is meant to act on it? These are service design questions, and different communities will answer them differently.

Where I land is that enforcement should follow the authority boundary. If extra information has to be sent for the game to work well, the service still judges actions, timing, consistency, and behavior. It can log, validate, rate-limit, and enforce policy in the place where truth already lives. That feels more honest than asking the client to forget what it was already told.

## Fairness is a social thing with technical teeth

Fairness is not produced by pretending clients are magic boxes. Fairness is produced by shared rules, transparent expectations, server authority, and enforcement that matches how the system actually works.

A community can allow modified clients. A community can forbid them. Both choices are valid. The important part is that players know the rules and do not quietly give themselves private advantages over everyone else on the same service.

That is why "consult the server rules" is not a decorative disclaimer. It is part of the model. The server operators run the world. They decide what sort of clients belong there. Uau335x is for places where that sort of work is permitted, and for research where no one else's play is on the line.

## What Uau335x tries to be

Uau335x tries to make its changes inspectable. The patcher uses named feature sections and exact-byte verification. The runtime exposes copied scalar data and snapshots rather than raw object pointers. The addon-side tools are for inspection, debugging, and manual UI work.

I want server operators to be able to look at the work and understand what changed. I want addon authors to know what data they are consuming. I want users to know what kind of client they are running. Mystery is fun in dungeons, less fun in executables.

The boundary I care about is transparent clients, explicit community rules, authoritative services, auditable modifications, server-side validation of meaningful actions, and server-side filtering for information that truly must remain secret. When practical tradeoffs require sending more information than the default UI should show, enforcement should judge behavior instead of relying on the client to be selectively forgetful.

Modified clients should not automatically be treated as illegitimate. They should be judged by what they do, how openly they do it, whether the community permits them, and whether they respect the authority of the service.

Clients refine the information model. Servers own the truth and enforce it.
