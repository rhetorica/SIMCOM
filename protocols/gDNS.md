
A. V. Lazuli \<support@nanite-systems.com\>
Nanite Systems Communications Corporation (NANOCOM)
September 2026

Signals Protocol Working Group
# PUBLIC MEMO

VERSION 0.3.0

# The Grid Domain Name Service Protocol


## Abstract

This document describes a protocol and server for binding and resolving names to object UUIDs in Second Life.  It is inspired by, but not directly based on, IETF RFCs 1035 (DNS) and 6762 (Multicast DNS).

## Status of this Memo

This document specifies a Company-Wide Best Current Practices (CWBCP) for the Nanite Systems Corporate Community, and requests discussion and suggestions for improvements.  Distribution of this memo is unlimited.


## Copyright Notice

Copyright (C) Nanite Systems Communications Corporation (2026).  All Rights Reserved.



## Table of Contents

1.0. Introduction
  1.1. Relationship with CAPS
2.0. Protocol Overview
  2.1. Scope
  2.2. Name Abandonment (Expiry)
  2.3. Conventions and Terminology
    2.3.1. Syntax
    2.3.2. Jargon
3.0. Communications Methods
  3.1. Channels
  3.2. Global Server Communications
  3.3. Timing, Fault Tolerance, and Retransmission
4.0. Naming Conventions
  4.1. Reserved Names
    4.1.1. Surname TLgDs and Personal Domains
    4.1.2. The 'u' TLgD
    4.1.3. The 'g' TLgD
  4.2. Exception: UUIDs
  4.3. Examples of gDNS Domains
5.0. Messages
  5.1. Exchange Logic
  5.2. Record Types
    5.2.1. The `G` Record Type
    5.2.2. `U` and `R` Records
    5.2.3. The `W` Record Type
    5.2.4. The `META` Record Type
    5.2.5. The `NS` Record Type
    5.2.6. The `SURNAME` Record Type
    5.2.7. The `AVATAR` Record Type
    5.2.8. The `RESERVED` Record Type
    5.2.9. The `LAND` Record Type
  5.3. `OBJECT`
  5.4. `LIST`
  5.5. `NAME`
  5.6. `RECORD`
  5.7. `UNASSIGNED`
  5.8. `UNKNOWN`
  5.9. `DROP`
  5.10. `EMPTY`
  5.11. `REGISTER`
  5.12. `INVALID`
  5.13. `SUBSCRIBE` and `UNSUBSCRIBE`
6.0. Claim Superiority
  6.1. Claim Disputation Process
    6.1.1. Anticipated Drops
  6.2. Claim Superiority Criteria
    6.2.1. Extensions to Claim Superiority Criteria
  6.3. Registration Eligibility in Hierarchical Settings
7.0. Resolution Rules
  7.1. Name Validation
  7.2. Claim Validation
  7.3. Expiry
  7.4. When to Announce?
8.0. Security Considerations
  8.1. Abuse
  8.2. Impersonation and Squatting
  8.3. Privacy Concerns
9.0. Future Developments
Appendix A. Complete Examples
A.1. Database fragment describing a gwDNS-capable local server
A.2. Database fragment describing a gwDNS global server
Author's Address


# 1.0. Introduction

Objects in Second Life do not ordinarily have canonical names.  Avatars are uniquely identifiable via user accounts, but in a complex environment with many interoperating devices that use a diversity of protocols to communicate, it becomes immediately desirable to have some means of querying the named objects present in the region and also resolving conflicts.  As of this writing, this is an increasingly common problem for the Nanite Systems ARES ecosystem, where identifying individual attachments or appliances for one-to-one communication is a key task currently addressed only through multiple incompatible and inexhaustive strategies.

**Example Situation 1: Connecting to PATH storage**

The ARES \_storage daemon parses a device specifier format that includes link numbers, UUIDs, and the device addresses known to the hardware manager.  The standard specifier for local storage, `link=3`, includes an implicit assumption that the thing to be mounted is part of the system's own linkset.  If one wishes to mount storage on another avatar's attachments or a rezzed storage server, then the UUID must be known in advance, which is brittle to the target avatar logging out or the storage's UUID changing.

**Example Situation 2: Automating furniture use**

ARES units can be configured to teleport home to fulfill curfew requirements, and afterward even to sit on furniture (i.e., stand inside a charging booth) using the 'dispatch' application.  However this again requires knowing the UUID of the furniture in advance.  Standard methods for presenting menus to owners (for force-sitting) are extremely awkward and generally involve a grid of buttons with overflowing text or numbers; ideally one would simply be able to issue an order like "b0b, sit on b0b.bed" and this would be comprehensible.  (Detecting compatible furniture has traditionally been done using sensors, which of course present their own problems; they must be filtered and tend to overflow.)

**Example Situation 3: Zap**

Originally, the standard `@zap` command targeted the unit's private bus channel, which was formed by subtracting their nine-digit UUID from zero (e.g. 999-54-5620 would get the private channel -999545620.) If no serial number was provided, then the command would go out over the public bus, hitting all nearby units.  Ideally the command would accept the unit's nominal designator, but as the name Field may contain spaces, a tighter alternative is more desirable.  Raw avatar usernames are not suitable for this application as `@zap` should not assume the target is an avatar.

**Example Situation 4: Naming Web resources**

Second Life's HTTP cap system is widely used for private communications with outside services and to coordinate messages between regions, but in all cases, since cap URLs are dynamic, some well-known name is required to act as an intermediary for dialog to be possible beyond the boundaries of a single region.

There have been several projects to operate public URL mappers that act as simple mediators for publishing name/URL mappings, some of which are listed [on the Second Life wiki](https://wiki.secondlife.com/wiki/LSL_HTTP_server#URL_Lifetime_Limitations) as "dynamic DNS" or "object DNS" solutions.  All of these services depended on single, privately-owned publication servers that have been defunct for many years.  Demand for this functionality demonstrably exists, but no protocol, implementation, or ecosystem is currently available.  Indeed, no effort has been made to produce any of these things, beyond brittle private mappers with added password controls as a gesture toward a multi-user environment.


## 1.1. Relationship with CAPS

All participants in the gDNS network are strongly encouraged to also implement the HW-CAPS service directory protocol, which approximates the functionality of another traditional Internet service (rpcbind/portmap).  Together these two services provide a navigable means of accessing resources within a region.  NANOCOM refers to this combination of services as Simcom.


## 2.0. Protocol Overview

Grid DNS defines a set of Messages that are used to define, query, and control names.  It operates in three modalities:

- multicast messages between hosts in a region
- one-to-one messages between hosts and regional servers
- one-to-one messages between regional servers and global servers


# 2.1. Scope

The initial Grid DNS implementation only covers communications within a single sim.  Although a complete system is defined in this standard for managing global names using HTTP-mediated servers, details are subject to change.

There are five types of Grid DNS devices:

 - A **client**, which is merely interested in looking up information on gDNS
 - A **host**, which contains some of the conflict resolution logic and is responsible for asserting its own assigned name when queried
 - A **personal server**, which provides information on behalf of other objects and limits itself to Records that are within the user's personal domain or u-prefixed domain (see Sections 4.1.1 and 4.1.2.)
 - A **registrar**, which provides information on behalf of other objects but limits itself to Records that are directly under its global (type `G`) Record (see Section 5.2.1.)
 - A **regional server**, which contains the full conflict resolution logic and is responsible for caching all active names in the region
 - A **global server**, which tracks all Records globally except region-specific (type `R`) Records.  This communicates with the network exclusively by talking to regional servers over HTTP.

Communications over intra-region chat messages are called "gDNS" or "Grid DNS."

Communications between regional servers and global servers occur over HTTP and are called "gwDNS" or "Gridwide DNS."

Devices other than gDNS regional servers MUST NOT generate the `UNASSIGNED`, `UNKNOWN`, or `EMPTY` Messages, and MUST NOT parse the `DROP` Message.  The `REGISTER` Message is unique to gwDNS and is used to streamline creation of subordinate global Records.

A regional server may be called a gwDNS local server if it is configured to communicate with a global server.  Simply saying "gwDNS server" is ambiguous and should be replaced with "gwDNS local or global server" to make it clear that both categories of participant are intended.


## 2.2. Name Abandonment (Expiry)

Unlike normal DNS, Grid DNS can verify that a name is still in use because the object to which it has been assigned is still present in the same region as the server.  As a result, most Records do not need a time-to-live (TTL) field.  However, there are edge cases, such as regional servers disappearing silently and Web addresses becoming defunct.  To handle these, Grid DNS employs special Secondary Records that contain expiry times when the information is useful.  These Secondary Records are used without distinction to allow cached entries to expire at the regional level, even though authoritative copies are retained at the global level and may have a different expiry time associated with them.

For regional servers, Records of the `U` and `R` type are invalidated only when the UUID they point to cannot be found in the region.  Dropping these Records does not affect descendants.  At the global level, `U` Records have a 24 hour TTL and must be periodically renewed (reannounced) by hosts to prevent this; this prevents the silent death of a regional server from leaving unreliable records behind indefinitely.  Global servers do not retain `R` Records.

Records of the `G` (global) and `W` types have full expiry behavior.  They last 24 hours in the global database and are also removed from regional server caches according to their `META EXPIRY` and `META WEXPIRY` Secondary Records, which last no more than one hour.  To control cache size, regional servers are not expected to indefinitely retain information on objects outside their own regions.  Significantly, `G` records are not dropped simply because they refer to a UUID which is not in the region, as they may point to objects in other regions.  `W` Records are Secondary Records that add an Internet URL to other Records; at the regional level, they inherit UUID-monitoring behavior from their Primary Record (`U`, `R`, or `G`).

Because regional Grid DNS is designed to be functional in the absence of a server, it is also possible for Records to conflict if they come from different sources, with neither being authoritative.  Rules for conflict resolution are discussed in Section 6.0.

Special Records (`LAND`, `AVATAR`, `RESERVED`, and `SURNAME`) are notionally permanent, although all but `RESERVED` records may be dropped under certain circumstances; see their individual entries under Section 5.2 for more information.


## 2.3. Conventions and Terminology

The key words "MUST", "MUST NOT", "REQUIRED", "SHALL", "SHALL NOT", "SHOULD", "SHOULD NOT", "RECOMMENDED", "NOT RECOMMENDED", "MAY", and "OPTIONAL" in this document are to be interpreted as described in BCP 14 [RFC2119] [RFC8174] when, and only when, they appear in all capitals, as shown here.

### 2.3.1. Syntax

The wildcard \* as used in this document refers to any value that would be valid in the indicated position.  For example, `OBJECT linden *` requests all Records for the name 'linden', but `OBJECT * NS` requests all Records of type `NS` regardless of name.

The keywords `PRI`, `SEC`, and `SPEC` indicate partial wildcards for Record Types. They indicate Primary Records, Secondary Records, and Special Records, respectively.

A gDNS Expression consists of a series of Words demarcated by Separators, which each consist of one or more spaces:

	<Word> ::= 1\* %x21-7e
	<Separator> ::= 1\* " "
	<Expression> ::= <Word> | <Word> <Separator> 1\* <Expression>

The Messages and Records defined in this document should be understood as Expressions. They are given in a simplified notation for legibility:

 - Blanks represent Separators and non-blanks comprise Words.
 - Terms in \<angle brackets\> denote placeholders that must be substituted for the surrounding Message or name to be valid.
 - Terms not enclosed in \<angle brackets\> are string literals.
 - The first Word of a Message's definition is the Command, which uniquely identifies how it should be parsed.
 - The protocol is case-sensitive, but names and UUIDs are not.
 - Within a Record definition, a term in \<angle brackets with ellipsis...\> indicates that the Field may consist of multiple words.  These are always located at the end of the Record definition.
 - An ellipsis of three periods (`...`) outside of a definition indicates that text in an example has been omitted for brevity.

During transmission, Message is prefixed with a Preamble, which is omitted from the examples and definitions given later in the document.  The current Preamble is:

	gDNS 1

So, the actual transmitted text of a `RECORD` Message might be something like

	gDNS 1 RECORD eisa.ns META REGISTRANT ffffffff-ffff-ffff-ffff-ffffffffffff

even though its definition is only:

	RECORD <name> <type> <content...>

The Preamble indicates to recipient devices what protocol and version is being used.  The current version of the protocol is 1.  To simplify parsing, integers MUST be used for protocol versioning.

A gwDNS Body is one or more Messages joined by linebreaks.  A linebreak is defined as any mixture of one or more LF or CR control codes:

	<Linebreak> ::= %x0d | %x0a | <Linebreak> <Linebreak>
	<Body> ::= <Message> | <Message> <Linebreak> <Message>

gwDNS participants MUST tolerate arbitrary mixtures of CR and LF characters and also ignore any superfluous whitespace they encounter.

Within LSL, the following single operations will adequately split a Body or Message into individual units:

	list Messages = llParseString2List(Body, [llChar(10), llChar(13)], []);
	list Words = llParseString2List(Message, [" "], []);


### 2.3.2. Jargon

For brevity and precision, several nonstandard terms are used to refer to participants or actions in the Grid DNS network occupying certain roles.

 - Claim: The expectation that a name will be recognized as belonging to oneself by the rest of the network's participants.  By extension, 'making a Claim,' or simply 'claiming' is the act of transmitting a `RECORD` Message that explicitly states this by describing a Primary Record for the name in question that includes the UUID of either oneself or an object that one is acting on the behalf of.
 - announcing or staking a Claim: sending a broadcast `RECORD` Message to the entire region that states a Claim as described above.  This should be done whenever a name is newly adopted, when a network participant is rezzed, when the region is restarted, or when a network participant enters a new region.
 - Claimant: An object making a Claim.
 - Attack \[on a Claim\] or Challenge: A targeted `RECORD` Message for a Primary Record that would conflict with a Claim.
 - superior Claim and Claim superiority: When two Claims are made against the same name, the superior Claim is the one that the name should be awarded to.
 - inferior Claim and Claim inferiority: When two Claims are made against the same name, the inferior Claim is the one that the name should not be awarded to.
 - Counterchallenge: An Attack sent in response to an Attack, most likely causing an infinite loop of repeated Counterchallenges.  Counterchallenges only occur when participants disagree about which Claim is superior.
 - Challenger \[on a Claim\]: A Claimant who transmits its own Claim in response to observing a Claim that it believes is inferior, with the intention of displacing the latter Claim.  Challengers are classified as either Incumbents, misconfigured Pretenders, or Bad Actors.
 - Incumbent or senior Claimant: A device that has hitherto been the sole user of a name and is now participating in a dispute over Claim superiority.
 - junior Claimant: A device that is in conflict with an Incumbent, whether or not its Claim is inferior.
 - Pretender: A participant in the network that erroneously believes it either has an uncontested Claim or a superior Claim, when in actuality another device exists that can make or has already made a superior Claim.
 - Bad Actor: An object that has been deliberately configured to misbehave when participating in the Grid DNS network, with the intent of causing problems or unfairly manipulating what traffic is permissible.
 - Cancellation: A `DROP` Message sent that targets a Primary Record set by someone else.  Conforming hosts MUST NOT send cancellations.  Private servers SHOULD broadcast cancellations to evict 'u' namespace squatters ONLY.
 - Cancelbot: A Bad Actor that specifically coerces Claimants into abandoning names for reasons that are not legitimately defined in the protocol standard.  This label is especially accurate if the object targets a group of users, a manufacturer, or the entire network.
 - Confabulator: A Bad Actor that returns invalid or inaccurate Records in response to query Messages with the intent of making Grid DNS unreliable or ineffective.
 - Squatter: A device that continues to send out Claims, ignoring Challenges, regardless of whether or not it transmits any Counterchallenges.


# 3.0. Communications Methods

## 3.1. Channels

All intrasim communication takes place on 0x47444E53 (`GDNS` in ASCII.)  All devices participating in the network are expected to handle incoming queries to some limited extent.  It is abnormal for any device to repeatedly access the gDNS network with any appreciable frequency, and this may constitute abuse (see Section 8.1).


## 3.2. Global Server Communications

gwDNS communication happens over bidirectional HTTP.  Each HTTP exchange contains a batch of gDNS Messages separated by linebreaks in the HTTP Body.  The gwDNS protocol uses certain extra Fields and Messages, which are noted as gwDNS-exclusive when appropriate.


## 3.3. Timing, Fault Tolerance, and Retransmission

Second Life has a reputation for dropped messages and unpredictable latency which is mostly undeserved.  In our experience over 13 years of monitoring and working with SL scripts, all transmission problems can be attributed to the following causes:

- Attempts to communicate with scripts on avatars while the avatar is still logging in or arriving in a new region.  This is the only situation in which messages actually need to be repeated to ensure reliable transmission.
- Event queue overflow, caused by too many messages being received at once by a script that is too slow to handle them all.  A software engineer who is aware of this problem and rigorously tests for it will not have issues with it.  Event queue overflow can also be caused by a deliberate or accidental denial-of-service attack; see Section 8.1.
- Packet loss between the viewer and simulator. This is not relevant to communication between scripts.
- Simulation pausing for several seconds when a new avatar enters the region.  This is primarily a subjective problem for users and gives the impression of technical issues that do not actually affect scripts very much.  `llSetTimerEvent()` and `llSleep()` do not use wall clock time, so a script that is waiting e.g. 5 seconds to collect messages is unaffected by these pauses, and will reliably wait 5 seconds of simulated time.

To deal with the first issue, personal servers and hosts attached to avatars MUST wait 15 seconds after arrival in a new region to announce Records.  The other issues are outside of the scope of this protocol.

Following a region restart, HTTP caps reserved by scripts are invalidated and must be recreated; regional servers will have to update their `W` and `META WEXPIRY` Records and then reintroduce themselves to all known global servers.

At the global level, there are known problems with the reliability of SL's HTTP facilities.  Both incoming and outgoing HTTP requests do sometimes randomly fail, resulting in error responses being received by either the script inside SL or the remote host.  To a remote host, these messages may only be distinguishable from a region restart or a dead server through repeated attempts.

Implementers MUST test behavior around HTTP errors in the 400 and 500 range, and be prepared to retransmit HTTP bodies that fail to arrive.  Global server implementations MUST cache outgoing messages that fail to send, and attempt to re-send them 3 times (at 1000 ms, 5000 ms, and 10000 ms intervals.)  If all messages fail, then the regional server is dead and should be purged, but note that it could reintroduce itself later (with the same UUID but a new `W` URL) if its home region is down for extended maintenance.

Additionals caveats and technical limitations that need to be addressed are listed on the Second Life wiki.  These are subject to change without notice as Second Life's technology evolves.  In particular, https://wiki.secondlife.com/wiki/LlHTTPRequest#Caveats and https://wiki.secondlife.com/wiki/LSL_HTTP_server.



# 4.0. Naming Conventions

A name consists of one or more segments separated by periods (".", 0x2e).  Periods at the start or end of a domain name are ignored.  Multiple successive periods are treated as identical to a single period.

A name segment is defined as follows:

 - Contains only letters, numerals, and hyphens
 - Is not a valid UUID (a hexadecimal string of the format xxxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx)
 - Does not start with a hyphen
 - Does not end with a hyphen

Name segments are case-insensitive.

This is similar to the definition for standard DNS from RFC 1123, aside from the prohibition on UUIDs.  Second Life first names are allowed to consist entirely of numerals.

Following RFC 1123, gDNS implementations MUST handle names of up to 63 characters total and SHOULD handle host names of up to 255 characters total.

Due to channel limitations (SL chat messages cannot exceed 1024 bytes), the longest permissible name is one that fills the available space in the worst-case message, which is a `RECORD` for a maximum-length `META CONTACT` field with the longest possible value for the protocol version identifier:

	"gDNS 2147483647 RECORD " name " META CONTACT " (256 bytes)

This uses 293 bytes, leaving 731 bytes, or ASCII characters, for the name.  There is no good reason to use a name this long, and indeed the maximum possible length that can be crammed into a message without fail may be lower in future versions of the protocol.

If a valid UUID is detected in the name Field of a query, then servers should return that UUID instead of attempting to resolve it to another value.  It is an error for any valid UUID to be assigned as a name.

Crucially, unlike standard DNS, gDNS names begin with the top-most node and get more specific from left to right, like a pathname, rather than the reverse.  Thus "www.example.com" in DNS would be rendered as "com.example.www" in gDNS.  As a result a final period is never part of a name.  Trailing or leading periods are ignored.  Repeated periods are treated as a single period.

If a name is exactly `.` it represents the root node of the gDNS hierarchy.

Examples of valid and invalid names:

| Name                                   | Validity   | Reasoning                                         |
| -------------------------------------- | ---------- | ------------------------------------------------- |
| .                                      | Valid      | Root node                                         |
| ..                                     | Invalid    | No segments                                       |
| ffffffff-ffff-ffff-ffff-ffffffffffff   | Invalid    | Is a valid UUID.  Regional servers MAY resolve this anyway; see Section 4.2 and Section 7.1. |
| ffffffff-ffff-ffff-ffff-ffffffffffff.x | Invalid    | Contains a valid UUID                             |
| -                                      | Invalid    | Segment begins or ends with a hyphen              |
| 0                                      | Valid      | Single-segment name                               |
| THE_FOG_IS_COMING                      | Invalid    | Contains a non-alphanumeric, non-hyphen character |
| ..The.fog.is....cOming....             | Valid      | Cleans up to the.fog.is.coming                    |


## 4.1. Reserved Names

The following top-level gDNS domains (TLgDs) have special behavior:

 - known avatar surnames
 - u
 - g

The list of valid TLgDs is not a closed set; objects may claim any top-level name.  The above special prefixes are provided to allow objects to limit competition by choosing names that have been reserved for their owners' exclusive use.

If a device stakes a claim under one of the special top-level domains, it MUST conform to the criteria for those domains as defined below.


### 4.1.1. Surname TLgDs and Personal Domains

Avatar usernames have two parts, a first name and a last name.  When the last name is "Resident," most newer applications recognize that this is a placeholder name and only represent the avatar with their first name.

It is highly desirable to be able to use one's own name as part of a domain name, so gDNS provides two explicit structures for assigning names based on an avatar's username, while also balancing the interests of others.

Two-segment names of the syntax <last name>.<first name> are the ideal domain to contain names of objects that are personally owned.  This is called a personal domain.  However, since gDNS allows nearly any top-level name to be claimed, the chance of accidentally assigning a top-level name matching an individual's last name is high.  Thousands of last names have been used, but many are extremely rare or completely dead, and it would be unfair to forbid all use of last names entirely.  Moreover there is no way to programmatically query whether a last name exists (unless a full name is already known), and storing an exhaustive list of last names in a regional server would exhaust the server's limited available memory.

The following strategy MUST be used:

1. When an avatar enters the region, regional servers MUST check to see if the second-level personal domain of the avatar is already registered.
2. If the second-level domain is registered and is not of type `AVATAR` then it must be `DROP`ped immediately, along with all its descendants.
3. If an object belonging to an avatar attempts to claim a name under the avatar's personal domain, then the avatar is recognized as participating in the surname TLgD space, even if the claim fails for other reasons (such as improper `G` Record attestation.)
4. Once an avatar participates in the surname TLgD space, its surname MUST be honored.  Regional servers MUST register a `SURNAME` Record for the TLgD when this occurs.
5. If the creation of a `SURNAME` Record conflicts with other Records, those Records are invalid and MUST be `DROP`ped.
6. Global servers store `SURNAME` Records permanently.
7. Regional servers participating in gwDNS MAY query global servers when receiving new top-level registrations of the `R` type to ensure that these registrations do not conflict with `SURNAME` Records that the regional servers do not have cached.
8. Global servers MUST reject registrations of `U` and `G` Records that conflict with existing `SURNAME` Records.
9. Only `AVATAR` Records that legitimately describe personal domains may be registered directly under `SURNAME` Records.
10. Personal domains are owner-only: Primary Records within them MUST point to objects owned by the `AVATAR` Record's UUID.

If a regional server receives an `OBJECT` Message requesting Records for a two-part name, and the two-part name is not currently in use, the regional server MAY attempt to resolve it to an `AVATAR` Record:

1. Translate the name into a username by transposing the first and last names.
2. Use `llName2Key()` and `llRequestUserKey()` to get the UUID.
3. If this is successful, return a `RECORD` Message as though an `AVATAR` Record exists, but the server MUST NOT create actual `AVATAR` and `SURNAME` Records in its database, as the subject has not actually participated in the surname TLgD namespace.
4. Reverse the search with `llGetUsername()` and `llRequestUsername()` to verify that the name is actually the avatar's current username.  If it is an obsolete name, the regional server MAY send a notice on channel 0 to the owner of the inquiring object, warning that a faux pas has committed and that the offending device should be reconfigured to use the correct name.

This ensures that legitimate lastname.firstname claims cannot be usurped, though they can still be impersonated in an avatar's absence.  Regional servers SHOULD prepopulate their databases with certain well-known surnames, like Linden and Resident, to preempt squatting on high-value impersonation targets.

Regional servers MAY check new registrations of Names with two or more segments to verify that they do not conflict with an existing avatar.  If they do so, they MUST protect obsolete names the same way they protect current names, as this matches Linden Lab's own policy on the re-use of old names.

Avatars are limited to one `AVATAR` Record under the surname space.  Even though name changes can cause multiple names to resolve to a single avatar, regional and global servers MUST NOT permit a single avatar to hold multiple `AVATAR` Records under the surname TLgD space, as this unduly benefits frequent name-changers, may impede blacklisting, and complicates decisions around whether an avatar has participated in the surname TLgD space.

Primary Records within personal domains can be of any type, however a user might choose to avoid `R` (regional) Records as they are not required to be vetted for authenticity as thoroughly as Primary Records of other types.


### 4.1.2. The 'u' TLgD

The 'u' namespace is provided as an unambiguous alternative to personal domains (see previous Section.)  Its direct children MUST NOT be any type other than `AVATAR`.  u-prefixed names are particularly desirable for avatars with the Resident surname, although they are available to all avatars.

If the avatar's surname is Resident, then its u-prefixed name is simply its first name.  For example, rhet0rica Resident's u-prefixed name is u.rhet0rica.

If the surname is not Resident, then its u-prefixed name is the first name followed by a hyphen and then the last name.  For example, Governor Linden's u-prefixed name is u.governor-linden.

As with personal domains, Primary Records under u-prefixed names MUST point to objects owned by the same UUID identified by the `AVATAR` Record.

If an avatar has changed its name in the past, the same UUID will appear in response to `llRequestUserKey()` for each name.  Only the avatar's current name is allowed to be used for an `AVATAR` Record under 'u'.  This ensures the 'u' namespace is a faithful 1:1 representation of its users.  Verify the name being sought is current with `llGetUsername()` and `llRequestUsername()`.

As with unregistered personal domains, a regional server MAY elect to recognize obsolete names in response to `OBJECT` queries targeting specific names directly under 'u'.  If it does so, it MAY send a notice on channel 0 to the owner of the inquiring object, warning that a faux pas has committed and that the offending device should be reconfigured to use the correct name.

The single-segment domain name 'u' MUST always have a `RESERVED` Special Record and MUST NOT be used for any other purpose.

Records under the 'u' namespace can be of any primary type, and can be reliably trusted to not belong to impersonators.


### 4.1.3. The 'g' TLgD

The 'g' namespace is provided to give a rough equivalent to the 'u' namespace to group-deeded objects.  As such it may not contain registrations of the `U` primary type.

To be eligible for a name in the 'g' namespace, the device MUST be deeded to its land group.  As there is currently no way of retrieving the name of a group from within LSL, the second-level names in this space MUST be one or more hyphen-separated or null-separated words taken from the start of the parcel name: for example, a device deeded to the land group in the parcel "Eisa City (Nanite Systems)" could claim a name under:

    g.eisa-city
    g.eisacity
    g.eisa

Since "(Nanite Systems)" contains illegal punctuation and we would like to keep the sanitization procedure simple enough to implement without a replacement regex (which LSL still lacks), only the first two words of the parcel name are usable in the current version of the protocol.  If the first word contains punctuation then the g.\* namespace is completely unusable.  This constraint may be revisited in the future as efficient methods become available.

The single-segment domain name 'g' MUST always have a `RESERVED` Special Record and MUST NOT be used for any other purpose.

Name claims under 'g' MUST NOT be at the secondary level; these entries will be automatically created with the `LAND` Special Record type.

There is a major caveat to 'g' names.  Unlike personal domains and u-prefixed names, second-level g-prefixed names are not actually tied to a specific owner UUID and can be shared by multiple unrelated communities that happen to have the same name.  This is because it is not practical to evaluate the superiority of parcel or land group claims: parcels can be renamed at any time and there are currently no tools available for determining the age or name of a group.  Users of the 'g' namespace SHOULD create a third-level `G` Record to function as their source of authority.

For example, creating a `G` record called

	g.eisa.city

would be an effective way to combine the controls of the 'g' namespace with the `G` record type while also capturing the name of the parcel.


## 4.2. Exception: UUIDs

If any participant in the gDNS system receives a request for a name that happens to be a valid UUID, then the response should always be for that UUID to resolve to itself, and the result should not be cached.  This is called an intrinsic Record.  It is an error for a valid UUID to be assigned as a name to another object.  Specific definitions for intrinsic Records can be found in Section 7.1.


## 4.3. Examples of gDNS Domains

Conforming ARES (0.5.8+?) units can be configured to assign u.\*.\* names for their components and avatars, mostly resolved using active light bus device addresses:

| Name                        | Target                                        |
| --------------------------- | --------------------------------------------- |
| u.rhet0rica                 | d69ca06e-aa22-49e4-86e1-42677e26f3f5 (avatar) |
| resident.rhet0rica          | d69ca06e-aa22-49e4-86e1-42677e26f3f5 (avatar) |
| u.rhet0rica.ao              | light bus device                              |
| u.rhet0rica.battery         | light bus device                              |
| u.rhet0rica.connectors      | light bus device                              |
| u.rhet0rica.controller      | light bus device                              |
| u.rhet0rica.cortex          | light bus device                              |
| u.rhet0rica.horns           | light bus device                              |
| u.rhet0rica.icon            | light bus device                              |
| u.rhet0rica.matrix          | light bus device                              |
| u.rhet0rica.shield          | light bus device                              |
| u.rhet0rica.sign            | light bus device                              |
| u.rhet0rica.system          | ring 2                                        |
| u.rhet0rica.system.kernel   | ring 1                                        |
| u.rhet0rica.system.storage  | ring 3                                        |

Despite being attachments, these Records are type `R` by default, to prevent stalking via gwDNS.

Various NS products will reserve default names also (this list is far from exhaustive):

| Name           | Device                                       | Selection Mechanism                          |
| -------------- | -------------------------------------------- | -------------------------------------------- |
| ax.central.0   | ARES Xanadu software server                  | derived from existing axcentral:0 name       |
| oxq.6234502    | oXq.663.1e Ocua drone                        | automatically chose the designation 6234502  |
| wcn.moonlight  | WCN/2 wireless charger                       | automatically selected name moonlight        |
| obf.x8.895a    | Orion Foundries Arachne X8 bed               | UUID 895ae546-606d-71fe-b6d9-1448966613e8    |
| ods.06d7       | Orbital Defense Systems Radiant turret       | UUID 06d7684f-e760-dc72-6047-aab721afb61a    |
| nscp.394d      | NS Consumer Products Division Convergence    | UUID 16d0-013f-eeac-ef23-cddb50341317        |
| wcn.8230       | WCN/3 wireless charger                       | UUID 8230eacb-18de-dd98-ef07-3e438668e230    |
| nsx.b724       | NS Export ExARC                              | UUID b7248fb0-b75c-5bb6-8380-07bbc440e0cf    |

These examples are all `R` (regional) Records not intended to be propagated to the Gridwide DNS service, although manufacturers could set up e.g. an `ods` broker that maintains `G` (global) Records for devices that solicit it via its `W` (web) Secondary Record.

Since short names ending in 4 UUID digits are at an increased risk of collision, automatic resolution through random selection of four new hex digits is anticipated as a fallback.  Devices that are capable of registering UUID-based identifiers should have some mechanism to extend the superiority rules (see Section 6.1) to favor rightful claimants over randomly-selected ones in case the random selection causes a new conflict.

Although most NS products use a \<division\>.\<UUID-prefix\> format, vendors are encouraged to (a) create default names that are diverse in structure, and (b) allow users to set custom names or at least to customize the last name segment.  Name diversity improves flavor, variety, and user attachment and contributes greatly to the utility and value of naming schemes generally.

Another paradigm for naming is to follow a hierarchy of ownership, as is typical for Internet domain names; we might see a long traditional Internet name like "wsdps364.wsdl.uk.ibm.com" yield counterparts like "eisa.ns.dcp.dc3" for a Display Case at the Digital Courtesan Program in Eisa.  This style of naming is more futureproof than default names as they are less likely to encounter conflicts in a gridwide naming system.

See Appendix A for more examples.


# 5.0. Messages

The Messages defined in this edition of the protocol are:
`RECORD <name> <type> <content...>`
`DROP <name> <type> <content...>`
`OBJECT <name> <type>`
`UNASSIGNED <name> <type>`
`LIST <prefix> <type>`
`EMPTY <prefix> <type>`
`NAME <type> <uuid>`
`UNKNOWN <type> <uuid>`
`REGISTER <uuid> <name> <content...>`
`INVALID <reason> <name> <type> <content...>`
`SUBSCRIBE <name>`
`UNSUBSCRIBE <name>`

The `OBJECT`, `LIST`, and `NAME` Messages are classified as queries or query Messages.


## 5.1. Exchange Logic

Most interactions on the local gDNS network fit one of the following patterns: announce, object, list, update, renew, and drop.

During an announcement interaction, a host wishes to stake a claim to a given name.  It simply broadcasts a `RECORD` Message for this name.  After doing so it MUST wait 2 seconds for competing `RECORD` Messages to be sent back.  If a `RECORD` arrives for the same name that supersedes the host, then the claimstaking has failed and the host MUST send out a `DROP` Message, cancelling its previous declaration, and select a new name.  Superiority rules are defined in Section 6.0.

During an object interaction, the issuing machine is seeking one or more Records assigned to a specified name.  It sends out a broadcast `OBJECT` Message, collects responses (which will be either `RECORD` or `UNASSIGNED`) until a timer interval is hit, and then chooses which of those responses to report to the host application that requested the Record in the first place.

During a list interaction, the issuing machine is seeking all the Records under a certain hierarchy node on the available gDNS servers.  It sends out a broadcast `LIST` Message, waits until a timer interval to receive Messages, and then decides what to do with the data.

An update interaction is when a host wishes to modify a Record without releasing it, typically a `META` or `W` Record.  Simply broadcasting a new `RECORD` Message is enough.

Certain types of Records MUST be periodically renewed: these are `G` and `W` Records.  Every 12 hours the host should send the `RECORD` Message again.  `G` and `W` Records expire after 24 hours of neglect, which can cause an entire `G` hierarchy to be deleted.  `G` (global) Records are only valid if there is a gwDNS-enabled regional server available to relay them to a global server.

A drop interaction is when a participant wishes to relinquish a claim to a name; this is done by broadcasting a `DROP` Message.  No wait or response is required.

The recommended timer interval for waiting is 2 seconds.  This is generally enough to ensure all script events have fired even in the busiest sims.


## 5.2. Record Types

Standard DNS supports a number of different Record types, allowing a single name to refer to multiple addresses for different services.

Under Grid DNS, Records are classified as primary, secondary, or special.  A name MUST have exactly one primary or Special Record.

The Primary Record types are `G`, `R`, and `U`.  Only one Primary Record may exist per name.

The Secondary Record types are `W`, `NS`, and `META`.  A name may have up to 1 `W` Record, 1 `NS` Record, and one `META` Record of each `META` subtype, but only if there is a primary or Special Record.

The Special Record types are `SURNAME`, `AVATAR`, `RESERVED`, and `LAND`.  If a Special Record exists for a name, no Primary Records may exist for it.

Additionally, the special wildcard symbol `\*` may be provided in place of a type for all Messages except `RECORD`, and indicates that the inquirer is interested in all Records regardless of type.


### 5.2.1. The `G` Record Type

NOTE: This Record type pertains to gwDNS and will not be part of the initial release.

A Record of type `G` indicates that the Record is globally unique.  Its content consists of a UUID and a region name, separated by spaces:

    ffffffff-ffff-ffff-ffff-ffffffffffff Dolly Dreams

The actual format of a `G` Record is different during global queries, as these Records expire after 24 hours.  When a `G` Record is queried by a regional server, the global server should insert a remaining lifetime measured in seconds after the UUID:

    ffffffff-ffff-ffff-ffff-ffffffffffff 7200 Dolly Dreams

Regional servers then use this TTL to calculate a local expiry time no more than 1 hour in the future, which they may store however they wish.  Hosts only deal with the simple `G` content format, which excludes any timekeeping.

`G` Records may exist anywhere in the hierarchy, but can only be created under other names if the parent object stakes the original claim, or if the Record is in one of the user-limited hierarchies (u.\*, g.\*, and surnames) and has the correct owner.  An object that deliberately creates one or more `G` Primary Records for its descendants is considered a registrar, and SHOULD respond to queries relevant to these Primary Records, in addition to periodically reannouncing them every 12 hours to prevent expiry; see 7.3.

If a regional server that has no upstream (no gwDNS global server is connected) receives a `RECORD ... G` Message, and the dedicated server knows it is the only regional server in the region, it should rebuke the Message with `INVALID 3 <name> G <content...>`; see Section 5.12.


### 5.2.2. `U` and `R` Records

`U` Records represent avatar attachments.  They are only allowed at the third level or deeper within u.\* and surname hierarchies.

`R` Records represent objects within a single region that have no need to register a global name.  They are ideal for furniture, chargers, and other equipment which only functions in the local area.

Both `U` and `R` Records consist simply of object UUIDs for content.  At the regional server level, the entries are retained until the objects they point to are no longer present or the name is `DROP`ped.

At the gwDNS global server level, `R` Records do not exist.

At the gwDNS global server level, `U` Records are abandoned if the last regional server to report them goes silent for 24 hours.


### 5.2.3. The `W` Record Type

The `W` Record type represents an Internet address associated with the name, most commonly an HTTP cap provided by llRequestURL().  `W` Records are secondary; they are dropped if no primary or Special Record exists for the same name.  Each name may only have one `W` Record.

gwDNS global servers track the timestamp when `W` Records are announced, and drop `W` Records when they become 24 hours old.  Hosts should resubmit `W` Records every 12 hours.

The content format for the `W` Record type is normally simply:

    <url>

However, when gwDNS global servers are sending the `W` Record to gDNS regional servers, they prepend the number of seconds until the Record expires:

    <secs> <url>

The gDNS regional server should store the time-to-expiry separately, cap it at 3600 (1 hour), and calculate the timestamp at which the cached Record expires.  This information is not forwarded to hosts, who receive only the bare \<url\> as content.  This is the same behavior as used for `G` Records.  It can be accessed separately by querying the `META` Records for the name and looking for a `META WEXPIRY` Record; see Section 5.2.4.

`W` Records are not invalidated by Primary Records moving to a new region, as they are not guaranteed to actually refer to an HTTP cap operated by object itself, and can be any valid Internet URL.


### 5.2.4. The `META` Record Type

The `META` Record type represents additional information about the holder of a name.  `META` Records are secondary; they are dropped if no primary or Special Record exists for the same name.  Each name may have one `META` Record for each `META` subtype.

The format of a `META` Record is:

    <subtype> <content...>

where the type of the content depends on the specific subtype.

The supported subtypes are:

| Subtype      | Content     | Example                              | Definition                         |
| ------------ | ----------- |------------------------------------- | ---------------------------------- |
| `NAME`       | string(64)  | NS Convergence Type 144              | Human-readable name of the object (not necessarily `llGetObjectName()`) |
| `DESC`       | string(64)  | version 1.1                          | Human-readable description         |
| `OWNER`      | UUID        | ffffffff-ffff-ffff-ffff-ffffffffffff | Avatar that owns the object        |
| `REGISTRANT` | UUID        | ffffffff-ffff-ffff-ffff-ffffffffffff | The UUID that created the Record   |
| `CONTACT`    | string(256) | eisacentral.resident                 | A name or address for a supervisor |
| `EXPIRY`     | timestamp   | 2023-08-21T20:51:05Z                 | When the Primary Record expires    |
| `WEXPIRY`    | timestamp or "never" | 2023-08-21T20:51:05Z        | When the `W` Record expires        |
| `NS`         | name        | eisa.ns                              | The regional server responsible that last reported the Primary Record |

(Note that string fields MUST NOT contain characters outside the range 32-126 due to transport protocol restrictions.)

`META` Records may be automatically generated by gDNS regional servers, but should never be created for `AVATAR`s.  Similarly, `META OWNER` Records should not be created for `U` Records or any object in a user-limited namespace, since this is implied.

`META EXPIRY` Records are only relevant to `G` Primary Records and are updated by gwDNS-connected regional servers when they download a corresponding `G` Record from the global gwDNS server.  Hosts cannot set `META EXPIRY`.

`META WEXPIRY` Records are only relevant to `W` seconary Records and are updated by gwDNS-connected regional servers when they download a corresponding `W` Record from the global gwDNS server.  `META WEXPIRY` Records may have a value of 'never' (no expiry) if they are manually defined; this is used when configuring a gwDNS global server (see Appendix A.2 for an example.)  Hosts cannot set `META WEXPIRY`.

The `META NS` (name server) Record is used privately by gwDNS global servers to guarantee that stale `U` Records are eventually retired.  It should never be sent to regional servers or hosts, as doing so would leak user location data.  If the name indicated in a `META NS` Record ever expires or is dropped, then the `U` Records it created should also be removed.  `META NS` Records MUST point to names that have `NS` Records.


### 5.2.5. The `NS` Record Type

The `NS` Record type indicates that the holder of a name is a name server.  `NS` Records are secondary; they are dropped if no primary or Special Record exists for the same name.  Only one `NS` Record may exist for a given name.

`NS` Records should not be confused with `META NS` Records, which are pointers to names that have `NS` Records.

The content of the `NS` Record is an integer and indicates the server type:

    1 - personal server
    2 - regional server with no gwDNS connection
    3 - regional server with gwDNS connection (gwDNS local server)
    4 - gwDNS global server

gwDNS global servers are typically implemented using off-grid hosting.  They should be given well-known names marked with a `RESERVED` Record.  See Appendix A for examples of name server definitions.


### 5.2.6. The `SURNAME` Record Type

A `SURNAME` Record indicates that the name is a known avatar last name and therefore may not have other Records.  `AVATAR` Records may be created under it.

`SURNAME` Records have no content.  Regional servers are not obligated to keep `SURNAME` Records indefinitely cached, but should automatically maintain them for all avatars currently in the region.


### 5.2.7. The `AVATAR` Record Type

An `AVATAR` Special Record indicates that the name points to a known avatar.  Its contents are the avatar's UUID.

`AVATAR` Records are typically created automatically, as a result of a valid Record being claimed in a user-limited namespace.  For example:

1. An object creates a Record for `u.rhet0rica.system U ffffffff-ffff-ffff-ffff-ffffffffffff`
2. If not already known, the regional server also creates three `AVATAR` Records: u.rhet0rica, u.rhet0rica-resident, and resident.rhet0rica
3. If not already known, the regional server also creates `resident SURNAME`
4. If not already known, the regional server also creates `u RESERVED`

A regional server may automatically create `AVATAR` Records on its own initiative to assist with Message routing, but should not forward these Records to global servers unless a host actually asserts them.  This cuts down on low-value data and limits the scope of unintentional surveillance.

`AVATAR`s may not have Secondary Records.


### 5.2.8. The `RESERVED` Record Type

The `RESERVED` Special Record indicates that the name has some significance to gDNS itself and may not be assigned to an object.  Typically these are public namespaces (like 'g' or 'u') or identifiers assigned to global gwDNS servers.  Unlike `SURNAME` Records, `RESERVED` Records are permanent.

The content of a `RESERVED` Record is up to 64 printable ASCII characters (in the range 32-126) optionally describing why the Record is reserved for a human audience.  The 'u' and 'g' namespace Records should have an empty content Field.  See Section 4.3 for examples of usage.


### 5.2.9. The `LAND` Record Type

The `LAND` Special Record is used only for second-level names in the 'g' namespace.  It has no content.

`LAND` Records should be released if they have no descendants.

`G` and `R` Records are allowed to be created under `LAND` Records for any object, as though they were top-level names, provided the membership criteria for the 'g' TLgD has been met (see Section 4.1.3.)


## 5.3. `OBJECT`

The `OBJECT` Message has the syntax:

    OBJECT <name> <type>

It is generally sent in broadcast form by a host device that wishes to know the UUID assigned to a specified name, if one exists at all.

A device should respond to `OBJECT` only if:

    (a) the `OBJECT` Message relates to a `RECORD` that the device generated, or
    (b) the device is a gDNS server, in which case it may return a `RECORD` if one is available or `UNASSIGNED` if no suitable Record exists.


## 5.4. `LIST`

The `LIST` Message is similar to the `OBJECT` Message:

    LIST <prefix> <type>

If the device is not a regional server, it should respond to a `LIST` the same way it responds to an `OBJECT`, i.e. returning matching `RECORD`s or nothing at all.

If a gDNS server receives a `LIST` Message, however, it should return `RECORD`s for the name \<prefix\> and all Records under \<prefix\> recursively.  For example:

> Host sends:
>
>     LIST u.rhet0rica.system R
>
> Server responds with multiple Messages:
>
>     RECORD u.rhet0rica.system R 446ad00c-991c-4411-ad0a-333659c3df96
>     RECORD u.rhet0rica.system.kernel R 3258fe28-1d46-c970-0f05-c4bc4c16472c
>     RECORD u.rhet0rica.system.storage R c86e80db-e0b0-97f7-3077-31cc3a747887

A prefix consists of complete segments: "example.a" is a prefix of "example.a.a" but not a prefix of "example.aa"

When there are no Records whatsoever beginning with \<prefix\>, a gDNS regional server should return an `EMPTY <prefix> <type>` response.  As with most Messages, \<type\> here may be the \* wildcard.

gDNS personal servers may respond to `LIST` Messages, in which case they should monitor their avatar's u-prefixed domain, personal domain, or a subdomain thereof (for rhet0rica, these are "u.rhet0rica" and "resident.rhet0rica") and return `RECORD` Messages, but nothing else.  Personal servers are permitted to privately manage other objects with the same owner, but should not assume they have total control of any namespace (i.e., they should never return `EMPTY`), as there may be other personal servers belonging to the same user.

Regional servers should automatically create ancestor nodes so that `LIST` will still function even when the \<prefix\> itself has never been claimed, and personal servers should return responses when an ancestor is `LIST`ed even if that ancestor is not known to be claimed by the personal server.  These may be extremely large datasets, so the transmission rate should be throttled to prevent queue saturation.

To limit abuse and prevent flooding, `LIST` is not valid for the names u, ., g, or any name with a `SURNAME` record.  Conforming servers MUST NOT return results for descendant nodes if these names are queried, but MAY return results for the names themselves.


## 5.5. `NAME`

The `NAME` Message is used to identify the names associated with a particular UUID, and has the syntax:

    NAME <uuid> <type>

It may be handled either by a gDNS regional server or the device described by the UUID.  The expected response is one or more `RECORD` Messages, or `UNKNOWN` if there is no relevant Message.

In theory, this could have been a parameter to a single unified request (perhaps something along the lines of `SEARCH \* \* \<uuid\>`).  The `NAME` and `OBJECT` Messages are split up to simplify parsing.

Some Record types contain data other than UUIDs.  The device handling the request MUST only return Primary Records in response to a `NAME` Message.  It is an error to return a positive `NAME` match just because a text Field happens to contain the queried UUID, as write control mechanisms will work differently for such Fields.


## 5.6. `RECORD`

The `RECORD` Message is generated in response to various queries when a Record is known.  It is also broadcasted spontaneously by a device to assert a claim to a name:

    RECORD <name> <type> <content...>

For Records of type `R` and `U`, \<content...\> is always the UUID of an object or avatar.

For `G` Records, \<content...\> is a UUID followed by a region name, separated by spaces.

For `W` Records, \<content...\> is a URL.

For `META` Records, content is a Field name (`OWNER`, `NAME`, `DESC`, `REZZED`, or `CONTACT`) followed by an appropriate data value.

For `SURNAME` Records, there is no content.  These mark a given TLgD as reserved by the surname.firstname hierarchy.

When a query is made, it is typical to receive one or two positive `RECORD` responses: one from a regional server and one from the host or personal server that claims the name.  This is because gDNS is a peer-to-peer protocol that is meant to function even when no server is present in the region.  Consequently, conformant devices MUST wait and compare multiple arriving Messages (according to the claim superiority and full resolution rules described in Section 6.0 and Section 7.0) to ensure that the optimal Record is accepted as truth.  In most cases, conflicts will arise as challenges to claims rather than query-handling, but all devices MUST have a means of navigating responses from buggy or nonconformant implementations, including malicious implementations that deliberately generate inappropriate claims.

If a gDNS host receives a `RECORD` Message claiming its name and type for a Record that the host already believes it owns, then it should evaluate the two conflicting claims for superiority (see Section 6.0) and either challenge the claim with its own (superior) `RECORD` or accept defeat by broadcasting a `DROP` for its own Record, then seek a new name.  See Section 6.0.

Conflicts can affect any Primary Record except nested `G` Records, which must be assigned by their parent name and are considered authoritative.


## 5.7. `UNASSIGNED`

The `UNASSIGNED` Message is generated by a regional server when no Record of the specified type exists for the given name in an `OBJECT` Message.  It has the format:

    UNASSIGNED <name> <type>

The \<type\> Field should match the \<type\> provided by the `OBJECT` Message.  It may be the '\*' wildcard but should not be different from the original request.


## 5.8. `UNKNOWN`

The `UNKNOWN` Message is generated by a regional server when no Record of the specified type exists for the given UUID in a `NAME` request.  It has the format:

    UNKNOWN <type> <uuid>

The \<type\> Field should match the \<type\> provided by the `NAME` Message.  It may be the '\*' wildcard but should not be different from the original request.  Note however that an '`UNKNOWN` \*' Message does not mean the UUID is completely absent from the name registry; it might appear as a string in a text Field or similar.


## 5.9. `DROP`

The `DROP` Message is generated by a device when it wants to relinquish a claim to a Record.  It has the format:

    DROP <name> <type> <content...>

The \<type\> may be the '\*' wildcard, indicating that all Records of the given name should be dropped.

As with the `RECORD` Message, the `DROP` Message should be rejected unless it originates from a suitable UUID.  See Section 6.2.


## 5.10. `EMPTY`

The `EMPTY` Message is a special response generated when a `LIST` Message returns no results.  It should only be produced by regional servers.  It has the format:

    EMPTY <prefix> <type>

If the \<prefix\> itself matches one or more Records, then those should be returned instead of the `EMPTY` Message.


## 5.11. `REGISTER`

The `REGISTER` Message has the format:

    REGISTER <uuid> <name> <type> <content...>

It is only used in regional -\> global communications, when a gDNS regional server receives an unfamiliar Primary Record.  The first and second parameters describe the registrant, which is added to the Message so that the gwDNS global server can quickly assess the suitability of the registrant's claim under Section 6.0 and Section 6.2 rules.

However, this Message should not be sent if the gDNS regional server knows the registration is invalid.  For example, if the gDNS regional server receives an application for a user-limited namespace that it knows is invalid (because the registrant does not belong to the owner of the user-limited namespace) then it should yield an `INVALID 1` Message right away without contacting the global server.

The `REGISTER` Message replaces the normal `RECORD` Message, but only in this one situation.  Other `RECORD`s should be forwarded to the gwDNS global server verbatim, unless they are rejected.  This allows the `RECORD` Message syntax to be used for both updates and renewals.

Even `R` Records should be forwarded to global servers, to ensure they are not impersonating a `G` or `U` Record.  Global servers MUST NOT cache `R` Records.

If a `REGISTER` message for an `R` Record conflicts with a `SURNAME` Record that is not appropriate to the `R` Record's owner's personal domain, the regional server MAY choose to reject the name with an `INVALID 2` (superior claim) Message.  However, many `SURNAME` Records are dormant, so this is NOT REQUIRED.  Registrations that result in the discovery of a mismatched `AVATAR` Record MUST be rejected.


## 5.12. `INVALID`

The `INVALID` Message has the format:

    INVALID <reason> <name> <type> <content...>

It is sent by a global or regional server to refuse a `REGISTER` or `RECORD` Message.

The reasons are:

| # | Meaning                                            |
| - | -------------------------------------------------- |
| 0 | illegal identifier                                 |
| 1 | registrant is ineligible                           |
| 2 | superior claim already exists                      |
| 3 | unsupported Record type                            |
| 4 | name has a `RESERVED` or `SURNAME` Record          |
| 5 | unsuitable Record type for this scope              |
| 6 | name, source, or avatar is blacklisted for abuse   |


## 5.13. `SUBSCRIBE` and `UNSUBSCRIBE`

These Messages are sent by regional servers over the gwDNS protocol to indicate to gwDNS global servers that they wish to receive or not receive automatic updates for `G` Records, `RESERVED` Records, and related Secondary Records.  They may also be used by pairs of gwDNS global servers to coordinate information exchanges.

    SUBSCRIBE <name>

    UNSUBSCRIBE <name>

When sending a `SUBSCRIBE` Message, the regional server should first send the complete Records for itself, starting with the Records of any ancestors that are required to support its `G` Record, if it has one.  If a regional server does not have a `G` Record, then it cannot subscribe to updates.  Of particular importance is the `W` Record, which is where the subscription will actually be sent.

If a regional server receives HTTP traffic from an unexpected source then most likely the other device is a misconfigured gwDNS regional or global server, and the regional server should reply with `UNSUBSCRIBE`.

After receiving a `SUBSCRIBE` Message, the gwDNS global server should respond with its own identity (see Appendix A.2.)


# 6.0. Claim Superiority

Since Grid DNS is designed to be a decentralized protocol, conflicts are possible.  This process is referred to as disputing a staked Claim.  All participating devices MUST have a set of rules that guarantee naming conflicts have a reliable mechanism for resolution when they occur.


## 6.1. Claim Disputation Process

From the perspective of a junior Claimant, the decentralized disputation mechanism works as follows:

1. When a host is assigned a name, rezzed, or enters a region, it announces a Claim by broadcasting a Primary `RECORD` Message to the entire region with `llRegionSay()`.

2. If another `RECORD` Message arrives within a critical period after this (2 seconds of simulated time), and it describes a Primary Record for the same name but has a different Record Type or Content, then this is called an Challenge.  Normally, Claims must be abandoned when a Challenge is received in this time window, even if the Challenge appears to describe an inferior Claim.

3. If the host decides to abandon its Claim, it broadcasts a `DROP` Message to negate the Primary `RECORD` it just sent out.

4. However, if a conflicting `RECORD` Message arrives at any other time, then the host should challenge it by transmitting its own `RECORD` Message to the source of the conflicting `RECORD`, and add the offending `RECORD` message to its list of Anticipated Drops, described in Section 6.1.1.

5. Caveat: If a conflicting `RECORD` Message arrives during the critical period described above, and the host is certain that the other party is trespassing in reserved namespace (see Section 6.2), then it MAY issue a counter-challenge by repeating its own `RECORD` at the designated target.  The offending Message is added to the host's list of Anticipated Drops, described in Section 6.1.1.

The Claim superiority rules are generally evaluated by an Incumbent upon receipt of a junior Claim.  From the perspective of an Incumbent, the disputation mechanism will appear to be:

1. A `RECORD` Message is received containing a Primary Record, which pertains to a name that the Incumbent has already assigned to a certain UUID, transferring that Primary Record to a new UUID.

2. The Incumbent evaluates the criteria below to decide whether it should cede the name in dispute with a `DROP` broadcast or challenge the Claim by transmitting the expected `RECORD` Message to the other party.  The offending record is added to the Anticipated Drops list, described below.


### 6.1.1. Anticipated Drops

When a host intentionally issues a Challenge by transmitting its desired Primary `RECORD` Message to another party that has sent a conflicting Primary `RECORD` Message, there is a decent chance that poor or non-conforming implementations will continue sending Counterchallenges.  To prevent this from resulting in a perpetual loop, conforming hosts MUST implement a list of Anticipated Drops, which contain the text of the offending Primary Record, the UUID of the offending party, and the time at which the offending `RECORD` Message was first received.

The Anticipated Drops list is used as follows:

Success: If a `DROP` Message is received matching one of the Records in the host's Anticipated Drops list, then the Challenge is considered successful, and that Record's entry is removed from the list.  The host SHOULD then rebroadcast its original `RECORD` to the whole region, so that third parties have the most up-to-date information.

Failure: If a `RECORD` Message is received matching one of the Records in the host's Anticipated Drops list, then that is considered a denial of the Challenge, or a Counterchallenge.  If this happens, the host MUST abandon the name by broadcasting its own `DROP` and either going dormant or seeking a new name.  Failure to abandon a name after a Challenge has been refused is a catastrophic violation of the Standard.  Hosts MUST NOT refuse to accept failure.

Timeout: If an entry on the Anticipated Drops list reaches a critical age (5 seconds is RECOMMENDED) then the host should verify that the conflicting party is still present in the region.  If the other party is present, then it is assumed that the Challenge has been ignored, and the Challenge must be treated as a failure, as described above.  Otherwise the Challenge should be treated as a success, and the host's Primary Record should be rebroadcast.


## 6.2. Claim Superiority Criteria

In principle, when two devices claim the same name, the name ideally goes to the device for which the name is best suited.  This means that:

1. Reserved names should be prioritized: If the disputed name begins with a surname.firstname combination, and only one device belongs to the user firstname.surname as determined by `llGetUsername()`, then that claim wins, as the other claim is trespassing on a personal domain.  Hosts SHOULD NOT attempt to moderate the 'u' or 'g' namespaces, and are NOT REQUIRED to use `llRequestUsername()` to locate information on avatars that the region has not cached.  Personal servers SHOULD attempt to flag trespassers into their owner's 'u' namespace by broadcasting cancellations using the `DROP` Message, but MUST NOT cancel trespassers into the surname.firstname space.

2. Incumbents should be protected: The device that has been using the name the longest should win, to protect unintended usurpation of name usage.  Conflict discovery usually happens right after a name first enters use (as new claims are broadcasted to the entire region) so any challenge that arrives in good faith within 1-2 seconds of a device adopting a new name is almost certainly from a legitimate incumbent, and should result in a defeat for the newly-named object.

3. Walk away from conflict: Tiebreaking mechanisms such as object age, UUID, and protocol version can all be manipulated by a bad actor.  The only reliable solution, if a Challenge fails, is to avoid using a disputed name entirely.

Mechanisms for detecting and dealing with bad actors are discussed in Section 8.0.


### 6.2.1. Avoiding Collisions with Automatically Generated Names

Accidental name conflicts are most likely to occur when a large number of objects using the same automatically-generated naming scheme are rezzed simultaneously, such as when rezzing a prebuilt structure with a large number of gDNS-aware devices inside it.  No specific strategy for handling this situation is mandated by the protocol specification, as name generation is outside its scope. However, the following advice may be useful:

 - If you are creating a product that will include automatically-generated gDNS names, test rezzing large numbers of devices simultaneously to see how they behave.
 - If you want your devices to automatically select sequential numbers (camera-1, camera-2, etc.) then they are actually performing a group counting exercise.  In a worst-case scenario with a naive implementation, a sequential numbering system becomes a deranged array sort: it may take N devices a total of N^2 collisions to correctly organize, and can involve at least N^4 message-handling events, tanking region performance.  Conversely, the group can simply elect a leader (e.g. the lowest UUID or OBJECT_REZ_TIME) using a side channel who then hands out assignments (e.g. in ascending UUID or OBJECT_REZ_TIME order), which requires at most O(N^2) events.
 - An address space where names are selected at random has the same collision rate as keys in a hash table of the same size: if there are N participants in a space of size M, then each participant has an (N-1)/M chance of encountering a collision and there will be an average of approximately (N-1)\*N/M collisions per simultaneous mass deployment.  For a space of four hex digits, M = 65536, which is higher than the number of objects a single region can contain.


## 6.3. Registration Eligibility in Hierarchical Settings

When a regional server is present, additional rules must be considered.

The UUID of the object that sends a `RECORD` or `DROP` Message to a regional server is called the registrant.  Unless otherwise specified, this should be the UUID named in the Primary Record itself.  The exceptions are as follows:

 - `G` Records that are not at the top level should come from the parent.  For example, eisa.ns.dcp should be announced by eisa.ns should be announced by eisa.  Note also that these Records SHOULD be renewed every 12 hours as they expire after 24 hours without being announced.
 - `U` Records MUST come from any object owned by the avatar; this is called a gDNS personal server.  For example, u.rhet0rica.system may `DROP u.rhet0rica.horns *` in response to the horns device being removed from the avatar.
 - Secondary Record updates can come from the object or its creator.

Regional and global servers should track the registrant for each `U` Record with a `META REGISTRANT` Record.


# 7.0. Resolution Rules

The full logic for a conforming name resolution system is described below.


## 7.1. Name Validation

1. Sanitization: Convert to lower case and split the name on periods, discarding null segments. "..A.bC...." is the name "a.bc".
2. If a segment contains characters that are not hyphens or alphanumeric ASCII, reject it.
3. If a segment starts or ends with a hyphen, reject it.
4. If a segment is formatted like a UUID, behavior depends on the number of segments:
  a) If it is not the only segment, then the name is `INVALID` with reason 0 (illegal identifier), regardless of whether the name is being claimed or queried.
  b) If it is the only segment, then the string should be treated as a UUID rather than a domain name:
    i. Check if the claim or query matches the intrinsic definition for the given UUID:
      - a known avatar =\> `RECORD <uuid> AVATAR <uuid>`
      - an object whose OBJECT_ROOT has a non-zero OBJECT_ATTACHED_POINT =\> `RECORD <uuid> U <uuid>`
      - an object in the region =\> `RECORD <uuid> R <uuid>`
	ii. If the message is a query, and the UUID does exist, return the above intrinsic Record, but do not cache it.
	iii. If the message is a query and the UUID does not exist, return `UNASSIGNED <uuid> <type>`


## 7.2. Claim Validation

5. If the Message is a `RECORD` for a UUID that matches that UUID's intrinsic Record exactly, the regional server should ignore it and not cache it.
6. If the Message is trying to create a Record of a different type or content for a UUID, including Secondary Records, then the message should be rebuked with an `INVALID` Message with reason 0 (illegal identifier)
7. If the Message is trying to create a primary or Special Record for a name that already has a primary or Special Record, the following precedence applies: `RESERVED` > `SURNAME` = `AVATAR` = `LAND` > `G` > `U` > `R`.  Invalid claims should be rejected with reason 4 (name has a `RESERVED` or `SURNAME` Record) or reason 2 (superior claim already exists.)
8. If the claim is trying to create a new Primary or Special Record, it MUST NOT be a type that is incompatible with the parent's type.  `AVATAR` Records MUST be rejected if the parent is not the 'u' name or a `SURNAME` Record, with an `INVALID` Message of reason 5 (unsuitable Record type for this scope.)  The same message should be sent if a `LAND` Record is claimed anywhere else besides 'g', a `SURNAME` Record is claimed as a non-top-level domain, or an `AVATAR` Record is claimed anywhere but directly under 'u', a `SURNAME` Record, or an unclaimed top-level domain (which MUST be found to be the avatar's current surname; see below).
9. If the name begins with 'u.', then check the locally-verifiable criteria for u-prefixed names (Section 4.1.2):
  a) If it is at the second level, its name must be a single-word name that is currently in use by a registered 'name.resident' avatar username, or 'firstname-lastname' from a registered avatar with a non-Resident last name.  It must be verified to belong to an avatar with `llName2Key()` and `llRequestUserKey()` and then the name confirmed to be active using `llGetUsername()` and `llRequestUsername()`.
  b) If it is at the secondary level, it must be an `AVATAR` Record containing the UUID identified by `llName2Key()` and `llRequestUserKey()`.
  c) If it is at a deeper level, it must be an object whose owner matches the `AVATAR` Record named at the second level.  Third-level names are permitted without first registering `AVATAR` Records; if this happens successfully, the regional server MUST then create and announce the ancestral `AVATAR` Record, and retain it so long as a descendant name is active.
10. If the name begins with 'g.', then check the locally-verifiable criteria for g-prefixed names (Section 4.1.3):
  a) The object named in the Primary Record must be deeded to its land group.
  b) The second-level name must be one or more words taken from the start of the parcel name, either concatenated directly or with hyphens, e.g. "g.eisa-city", "g.eisa", or "g.eisacity" for the parcel "Eisa City (Nanite Systems)"
  c) Names under 'g' cannot be `U` Records.
  d) If the claim is successful but the second-level Record does not yet exist, the regional server MUST create and announce a `LAND` Record and retain it so long as it has descendants.
11. If the name's first segment is a surname that is already registered (i.e. a `SURNAME` Record exists), or if it is the current surname of the object's owner, then check the locally-verifiable criteria for personal domains (Section 4.1.1):
  a) The object must belong to the avatar named by its first two name elements (e.g. linden.governor.server must belong to Governor Linden)
  b) The first two name elements must comprise the name currently in use by the avatar, as verified using `llGetUsername()` and `llRequestUsername()`.  Otherwise the claim is rejected using an `INVALID` Message with reason 1 (registrant is ineligible).  This even applies if the personal domain resolves to a name previously held by the avatar.
  c) If the claim is valid but the second-level Record does not yet exist, the regional server MUST create and announce an `AVATAR` Record and retain it so long as it has descendants, even if the claimed name is not ultimately authorized because of a global conflict.
  d) If the first-level name is already in use but is not a `SURNAME`, then it MUST be `DROP`ped immediately along with all its descendants.  (Note that a second-level name conflicting with the `AVATAR` Record should be `DROP`ped when the avatar enters the region.)
12. If the regional server is connected to any global servers, and does not have a primary or Special Record for the name in question, it MUST forward the registration request, using `REGISTER`, to those global servers before authorizing it.
  a) If the claim is of type `G`, it MUST NOT come from the object itself unless it is in a position in the hierarchy where a parent `G` is impossible.  This is called self-registration, and results in a `META REGISTRANT` and `REGISTER <uuid>` Fields both pointing to the UUID named in the primary Field.  Records of type `G` MUST NOT be self-registered unless they are top-level names or at the third level in a u, g, or personal domain.  If a claim would result in sending an illegal `REGISTER` message, the regional server should immediately reject it with an `INVALID` Message with reason 1 (registrant is ineligible.)  See Section 6.2.
  b) If the global server discovers the existence of a `G` Record identifying another object, then the claim may be transferred if the registrants are identical.  Otherwise the new claim is rejected with an `INVALID` Message of reason 2 (superior claim already exists.)
  c) If the global server discovers the claim's second segment is a name that already has a registered `AVATAR` Record, the global server SHALL assume that the regional server already verified that this `AVATAR` is the owner of the object being registered, and does not interfere.
  d) If the global server discovers the claim's first segment has a `SURNAME` Record but the second name is not a known `AVATAR` Record, the global server SHALL send the `SURNAME` Record to the regional server in its reply body.  The claim MAY be permitted anyway by the regional server if it is of type `R`.  If the regional server chooses not to permit the Record, or if the Record is not of type `G`, it MUST reject the claim with an `INVALID` Message of reason 4.
  e) The global server MUST NOT cache Records of type `R`.
13. If a host encounters multiple claims to the same Primary Record, the weaker one is identified and rejected under Section 6.0 and Section 6.1.
14. Secondary Records MUST NOT be created by a source other than the UUID identified in the Primary Record or the regional server itself.  For example, an `NS` Record may be predefined in a configuration file, and a `META` Record may be automatically generated.


## 7.3. Expiry

1. `G` and `W` Records, as well as Secondary Records supported by `G` Records, remain in a regional server's cache for 1 hour at most.  They are to be purged sooner if the global server's 24-hour TTL budget expires first.  Hosts SHOULD actively repost these Records twice daily to prevent expiry.  Perhaps obviously, `META WEXPIRY` Secondary Records are also to be removed when the `W` Records they describe expire.
2. Secondary Records MUST be purged when the Primary Record is dropped or expires.
3. Regional servers MUST periodically check `U` and `R` Records, and `DROP` them if the target object is no longer in the region.  `DROP` Messages for `U` records must also be forwarded to connected global servers.  Personal servers and hosts MAY announce `U` Records whenever they arrive in a new region; see Section 7.4.
5. Global servers retain `U` Records for 24 hours; `U` Records SHOULD be renewed every 12 hours to prevent this.  The expiry of `U` Records is necessary to ensure a deactivated regional server does not leave any stale `U` Records behind.


## 7.4. When to Announce?

Personal servers and hosts are not required to proactively stake claims to `U` and `R` Records.  It is perfectly acceptable to withhold these Records until an actual `OBJECT`, `LIST`, or `NAME` query necessitates revealing them if the implementation or its user wishes for privacy.

However, if an implementation witnesses a claim against one of its names it must either relinquish the name or assert suspremacy (see Sections 6.0 and 6.1) by broadcasting a `RECORD` message to the region.

It is RECOMMENDED that personal servers and hosts proactively stake claims (by broadcasting them on rez, script restart, or region change) so that conflicts are addressed as soon as possible.  Users are most likely to be attentive during these times and will be better able to fix hosts that have been forced to relinquish their names.


# 8.0. Security Considerations

Like any protocol that facilitates the distribution of information, name services must be trustworthy regarding who and what can use them, either as information producers (creating and deleting records) and consumers (accessing records.) Further, as a multicast system, gDNS must be resilient against disruptive signals.


## 8.1. Handling Abuse

Channel flood attacks are a rare but potentially devastating strategy for disrupting and griefing in Second Life. In the worst-case scenario, an attacker targeting a multicast system rapidly transmits messages that generate multicast responses, overwhelming the region's capacity for executing scripts.  This can easily happen by accident: a ping message sent to N devices generates N pong replies, and if those replies are broadcast instead of targeted, N^2 events are fired, only N of which were intentional.


## 8.1.1. Preventing accidental floods in claim disputes

gDNS depends on broadcasting with `llRegionSay()` to ensure consistency, but replies to broadcasts can be one-to-one messages using `llRegionSayTo()`. Initial announcements of Records should be broadcasted, as should queries and `DROP` Messages. All other Messages MUST be directed at a single target whenever possible, with the exception of dispute resolutions.

A claim dispute exchange works as follows:

1. Following the reception of a `RECORD` that conflicts with a name that host A believes it owns, the host evaluates claim superiority criteria and decides whether to attack the claim or yield to it.
2. If the host yields to the claim, it broadcasts a `DROP` for its old Record and concerns itself with finding a replacement or wallowing in ignominy.
3. If the host attacks the claim, it sends the correct `RECORD` directly to the transgressor, host B, and sets a flag internally indicating that it is awaiting a yield on the record in question.
4. Host B is now in the same position that host A was in: it has received a conflicting `RECORD` and must yield or attack. It is not possible to distinguish receipt of a multicast message from receipt of an identical targeted message.

If both hosts have the same conflict resolution rules, then host A's assessment will stand, and at most the correction requires one `llRegionSayTo()` and one `llRegionSay()`. On the other hand, if host B has incompatible resolution rules but is not acting in bad faith, an infinite loop of 'counterattack' messages results.  (These Messages are called counterattacks, because they are attacks made following attacks.)

To prevent this, hosts MUST NOT reply to counterattack messages: if they are awaiting a `DROP` for a Record from a certain UUID and receive a `RECORD` from the same source reasserting that Record, then conformant hosts MUST "play along" by yielding anyway, allowing the name to be stolen, and issue a `DROP` message.


## 8.1.2. Non-multicast usage

If a device wishes to avoid multicast disputes entirely, it can look for regional servers with:

LIST . NS

...which will return all the names of name servers known to the system. Once these names are collected, those of NS type 2 or 3 can be sent an `OBJECT <name> PRI` message to discover their actual UUIDs and locate one or more regional servers nearby.

## 8.1.3. 



## 8.2. Impersonation and Squatting


## 8.3. Privacy Concerns


# 9.0. Future Developments

NANOCOM's initial implementation of the Simcom gDNS Suite does not include support for gwDNS, and therefore `G` rules will not be tested until later in the rollout process.  Experience may motivate revisions to how `G` Records are handled.

Currently there is no standardized mechanism for sharing a single global namespace; future versions might add a Record type for marking a namespace as public, or include a standard set of scripts for operating a registrar.

There is no equivalent of CNAME (alias) Records, even though these are very common in Internet DNS.  Such Records will likely only be added if demand or technical expedience clearly motivates a reason to include them, as queries are anticipated to be relatively slow.

There is no direct equivalent of DNS zones; the spec currently indicates that all gwDNS global servers should authoritatively mirror all Records except `R` Records and their dependents.  This may not be practical beyond a certain size.


# Appendix A. Complete Examples


## A.1. Database fragment describing a gwDNS-capable local server

| Name    | Type   | Content                                              |
| ------- | ------ | ---------------------------------------------------- |
| eisa    | `G`    | `54b045dd-d833-17b3-3ddd-52eca9f2e0a5`               |
| eisa    | `META` | `NAME EisaNet Root Authority`                        |
| eisa    | `META` | `OWNER d69ca06e-aa22-49e4-86e1-42677e26f3f5`         |
| eisa    | `META` | `REZZED 2024-05-30T09:32:05.232247Z`                 |
| eisa    | `META` | `REGISTRANT 54b045dd-d833-17b3-3ddd-52eca9f2e0a5`    |
| eisa    | `META` | `CONTACT rhet0rica.resident`                         |
| eisa    | `META` | `EXPIRY 2026-08-27T11:06:07Z`                        |
| eisa    | `META` | `NS eisa.ns`                                         |
| eisa.ns | `G`    | `54b045dd-d833-17b3-3ddd-52eca9f2e0a5`               |
| eisa.ns | `W`    | `http://simhost...` |
| eisa.ns | `NS`   | `3`                                                  |
| eisa.ns | `META` | `NAME EisaNet Root Authority`                        |
| eisa.ns | `META` | `OWNER d69ca06e-aa22-49e4-86e1-42677e26f3f5`         |
| eisa.ns | `META` | `REZZED 2024-05-30T09:32:05.232247Z`                 |
| eisa.ns | `META` | `REGISTRANT 54b045dd-d833-17b3-3ddd-52eca9f2e0a5`    |
| eisa.ns | `META` | `CONTACT rhet0rica.resident`                         |
| eisa.ns | `META` | `EXPIRY 2026-08-27T11:06:07Z`                        |
| eisa.ns | `META` | `WEXPIRY 2026-08-27T11:06:07Z`                       |
| eisa.ns | `META` | `NS eisa.ns`                                         |

In this case, eisa.ns is both a name server and the parent scope for Nanite Systems devices located in Eisa.  The global 'eisa' identifier is parked by also assigning it to the name server, even though only eisa.ns is actually configured as a name server entry.

All of the above Records would have to be sent to a gwDNS global server before a `SUBSCRIBE` Message could be sent.  The forward declaration and circularity of the `META NS` Record for 'eisa' are not problematic since `META NS` Records are only used to ensure `U` Records are destroyed when a name server is removed, and neither name has a `U` Record.


## A.2. Database fragment describing a gwDNS global server

| Name       | Type       | Content                         |
| ---------- | ---------- | ------------------------------- |
| simcom     | `RESERVED` | `reserved NANOCOM namespace`    |
| simcom.ns1 | `RESERVED` | `NANOCOM name server 1`         |
| simcom.ns1 | `W`        | `http://ns1.nanite-systems.com` |
| simcom.ns1 | `NS`       | `4`                             |
| simcom.ns1 | `META`     | `WEXPIRY never`                 |

These entries must be manually defined in the gwDNS global server's configuration file.  The regional server's own configuration file simply consists of its own name and the URLs of one or more global servers.


# Author's Address

Atarah Vella Lazuli
\<support@nanite-systems.com\>
NANOCOM Davies Research Institute
1100 Blazkowicz Road
Elysium, Mars
22+90771


# Full Copyright Statement

Copyright (C) Nanite Systems Communications Corporation (2026).  All Rights Reserved.

This document and translations of it may be copied and furnished to others, and derivative works that comment on or otherwise explain it or assist in its implementation may be prepared, copied, published and distributed, in whole or in part, without restriction of any kind, provided that the above copyright notice and this paragraph are included on all such copies and derivative works.  However, this document itself may not be modified in any way, such as by removing the copyright notice or references to the Nanite Systems Communications Corporation or other Nanite Systems organizations, except as needed for the purpose of developing communications standards in which case the procedures for copyrights defined in the Internet Standards process must be followed, or as required to translate it into languages other than English.

The limited permissions granted above are perpetual and will not be revoked by the Nanite Systems Communications Corporation or its successors or assigns.

This document and the information contained herein is provided on an "AS IS" basis and NANITE SYSTEMS AND THE SIGNALS PROTOCOL WORKING GROUP DISCLAIMS ALL WARRANTIES, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO ANY WARRANTY THAT THE USE OF THE INFORMATION HEREIN WILL NOT INFRINGE ANY RIGHTS OR ANY IMPLIED WARRANTIES OF MERCHANTABILITY OR FITNESS FOR A PARTICULAR PURPOSE.

