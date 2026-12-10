/*
 *            ▀▀██▀▀▀▀▀▄▄   ▀█▄       ▀█▀  ▄▄▀▀▀██
 *              ██      ██   ███▄      █  ██     ▀
 *     ▄▄▄▄▄▄▄  ██       ██  █ ▀██▄    █  ▀██▄▄
 *   ▄█▀  ██    ██       ██  █   ▀██▄  █    ▀▀███▄
 *   ▀█▄▄█▀     ██      ▄█▀  █     ▀██▄█  ▄     ▀██
 *   ██▄▄▄      ██     ▄█▀   █       ▀██  █▄    ▄█▀
 *  ▀ ▄   █▄  ▀▀▀▀▀▀▀▀▀     ▀▀▀        ▀  ▀▀▀▀▀▀
 *  ▄█    ██  THE GRID DOMAIN NAME SERVICE
 *   ▀▄▄▄█▀
 *
 */

// Minimal gDNS host for a device that claims a single pre-set name for itself

#include <utils.lsl>
#include <objects.lsl>
#include <gdns.lsl>


#ifdef SILENT
	#define QUIET
	#undef gdAlert
	#define gdAlert ; //
#endif

#ifdef QUIET
	#undef gdLog
	#define gdLog ; //
#endif

// Do we believe we currently hold our desired name?
integer claim_active = TRUE;

key me;
string myName; // retrieved from object description
string my1T = "R"; // my primary record type
string my1; // my primary record

float last_claim_time;

list anticipated_drops; // [expiry, id, record] -- if we receive all these records as DROPs before they expire, broadcast our my1 claim; if they all expire, abandon the name

// general behavior for when a claim fails:
claim_failure(string cause, key source) {
	if(cause == gdcDrop) {
		gdAlert("Grid DNS host " + (string)me + " has abandoned the name '" + myName + "' due to a DROP message from " + (string)source);
	} else {
		gdAnnounce(gdDropMessage(my1));
		gdAlert("Grid DNS host " + (string)me + " has abandoned the name '" + myName + "' due to a conflict with " + (string)source);
	}
	
	gdListenStop();
	claim_active = FALSE;
	anticipated_drops = [];
}

default {
	state_entry() {
		me = llGetKey();
		myName = gets(getp(LINK_THIS, [PRIM_DESC]), 0);
		myName = gdSanitizeName(myName);
		
		if(gdValidateName(myName) != TRUE) {
			gdAlert("Grid DNS host " + (string)me + " cannot initialize without a valid name; got: " + myName);
			return;
		}
		
		if(gdDetectNamespaceViolations_Client(myName, me)) {
			gdAlert("Grid DNS host " + (string)me + " cannot initialize with name '" + myName + "' due to a namespace violation");
			return;
		}
		
		if(my1T == "G")
			my1 = gdRecord(myName, my1T, me, llGetRegionName());
		else
			my1 = gdRecord(myName, my1T, me);
		
		gdListenStart();
		
		gdAnnounce(gdRecordMessage(my1));
		last_claim_time = llGetTime();
		claim_active = TRUE;
		
		gdLog("Grid DNS host " + (string)me + " online with name " + myName);
	}
	
	on_rez(integer p) {
		if(claim_active)
			gdAnnounce(gdDropMessage(my1));
		
		llResetScript();
	}
	
	changed(integer w) {
		if(w & CHANGED_OWNER) {
			llResetScript();
		} else if(w & (CHANGED_REGION | CHANGED_REGION_START)) {
			anticipated_drops = [];
			
			gdListenStart();
			gdAnnounce(gdRecordMessage(my1));
			
			llResetTime();
			last_claim_time = 0;
			if(!claim_active)
				gdLog("Grid DNS host " + (string)me + " online with name " + myName);
			claim_active = TRUE;
		}
	}
	
	listen(integer c, string n, key id, string m) {
		#ifdef VERBOSE
			echo("/me <<< " + (string)id + ": " + m);
		#endif
		
		float now = llGetTime();
		
		list args = gdSplitMessage(m);
		if(gets(args, 0) != "gDNS")
			return;
		
		integer their_version = (integer)gets(args, 1);
		string cmd = gets(args, 2);
		
		if(cmd == gdcObject) { // `gDNS 1 OBJECT <name> <type>`
		
			// check for queries against our record
			
			string name = gdSanitizeName(gets(args, 3));
			if(name != myName)
				return;
			
			string type = gets(args, 4);
			if(type != gdwcAny && type != gdwcPrimary && type != my1T)
				return;
			
			gdTell(id, gdRecordMessage(my1));
			
		} else if(cmd == gdcList) { // `gDNS 1 LIST <prefix> <type>`
		
			// check for queries against any prefixes of our name, including our name
			
			string prefix = gdSanitizeName(gets(args, 3));
			if(!gdIsPrefixOf(prefix, myName))
				return;
			
			string type = gets(args, 4);
			if(type != gdwcAny && type != gdwcPrimary && type != my1T)
				return;
			
			gdTell(id, gdRecordMessage(my1));
			
		} else if(cmd == gdcName) { // `gDNS 1 NAME <type> <uuid>`
		
			// check for queries against our UUID
			
			key subject = (key)gets(args, 4);
			if(subject != me)
				return;
				
			string type = gets(args, 3);
			if(type != gdwcAny && type != gdwcPrimary && type != my1T)
				return;
				
			gdTell(id, gdRecordMessage(my1));
			
		} else if(cmd == gdcRecord) { // `gDNS 1 RECORD <name> <type> <content...>`
		
			// check for competing claims to our name
			
			string name = gets(args, 3);
			if(name != myName)
				return;
			
			string type = gets(args, 4);
			if(!contains(gdNonSecondaryRecordTypes, type))
				return; // not threatened by this
			
			string record = concat(delrange(args, 0, 2), " ");
			if(record == my1)
				return; // this is just my record, it's fine
			
			// otherwise we have a competing claim
			
			// behavior depends on whether we just announced:
			if(now - last_claim_time <= gdYieldPeriod) {
				// they reacted quickly to us, assume it's an incumbent unless we can prove they're trespassing on our namespace
				if(contains(gdPrimaryRecordTypes, type)) {
					key subject = getk(args, 5);
					if(llGetOwnerKey(subject) != llGetOwner() // check this here to make sure we don't run into nameless owner trouble
					&& gdDetectNamespaceViolations_Client(name, subject)) {
						// they're trespassing, shoot them down
						
						gdTell(id, gdRecordMessage(my1));
						
						integer nti = llListFindList(anticipated_drops, [id, record]);
						if(!~nti) {
							anticipated_drops += [now + gdDropWaitPeriod, id, record];
							llSetTimerEvent(1.0);
						} else if(~nti) {
							// this same remote host is repeating a record we think is wrong
							// walk away from conflict to avoid spamming the network
							anticipated_drops = delrange(anticipated_drops, nti - 1, nti + 1);
							claim_failure(gdcRecord, id);
						}
						
						return;
					}
				} // can't debunk a special record
				
				claim_failure(cmd, id);
				
			} else {
				// this is probably some newcomer bumping into our name on accident; challenge it
				
				gdTell(id, gdRecordMessage(my1));
				
				integer nti = llListFindList(anticipated_drops, [id, record]);
				if(!~nti) {
					anticipated_drops += [now + gdDropWaitPeriod, id, record];
					llSetTimerEvent(1.0);
				} else if(~nti) {
					// this same remote host is repeating a record we think is wrong
					// walk away from conflict to avoid spamming the network
					anticipated_drops = delrange(anticipated_drops, nti - 1, nti + 1);
					claim_failure(gdcRecord, id);
				}
			}
			
		} else if(cmd == gdcDrop) { // `gDNS 1 DROP <name> <type> <content...>`
		
			// politely relinquish our name if demanded
			
			string type = gets(args, 4);
			if(type != gdwcAny && type != gdwcPrimary && type != my1T)
				return;
			
			string record = concat(delrange(args, 0, 2), " ");
			
			integer nti = llListFindList(anticipated_drops, [id, record]);
			if(~nti) {
				// challenger has capitulated
				anticipated_drops = delrange(anticipated_drops, nti - 1, nti + 1);
				
				if(!count(anticipated_drops))
					gdAnnounce(gdRecordMessage(my1));
				
				return;
			}
			
			// check for hostile DROPs of our record:
			string name = gets(args, 3);
			string content = concat(delrange(args, 0, 4), " ");
			
			if(gdRecord(name, my1T, content) != my1)
				return;
			
			string drop_type = gets(args, 4);
			
			if(drop_type != gdwcPrimary && drop_type != gdwcAny && drop_type != my1T)
				return; // DROP pertains to a record type we never claimed (maybe we changed record types?)
			
			claim_failure(cmd, id);
		}
	}
	
	timer() {
		if(count(anticipated_drops)) {
			claim_failure(gdcRecord, getk(anticipated_drops, 1));
		}
		llSetTimerEvent(0);
	}
}
