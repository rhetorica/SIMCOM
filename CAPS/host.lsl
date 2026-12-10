/*
 *
 *     ▄█▀▀▀▄       █      ██▀▀▀▀█▄  ▄█▀▀▀▀▄  
 *   ▄█▀     █     ███     ██    ██  ██    ▀  
 *   ██           █  ██    ██▄▄▄▄█▀  ▀██▄▄   
 *   ██          █    ██   ██          ▀▀██▄   
 *   ▀█▄     █  █▄▄▄▄▄▄██  ██        ▄    ██   
 *     ▀█▄▄▄▀  █        ██ ██        ▀▄▄▄▄█▀  
 *
 *   CAPABILITIES ACCESS PROTOCOL FOR SECOND LIFE
 *
 */

#include <utils.lsl>
#include <objects.lsl>

// permissively-licensed:
#include "ARES/api/version-compare.h.lsl"
#include "ARES/api/database.h.lsl"

#define ENABLE_DATABASE

#define CAPS_AV_VERSION "0.4.1"

#define C_CAPS 411
#define C_RLV_NOTIFY 300000411
#define C_RLV_STATUS 300000412

list services; // [name, version, status]

string RLV_PATH = "~CAPS";

#define STATUS_UNKNOWN 0
// only in host inventory:
#define STATUS_STOWED 1
// request has been made to put service in #RLV:
#define STATUS_DEPLOYING 2
// present in #RLV SharedWear:
#define STATUS_DEPLOYED 4
// request has been made to attach:
#define STATUS_BOOTING 8
// definitely attached:
#define STATUS_ACTIVE 16

#define STATUS_MASK 31

// (flag) in use; no room for new connections:
#define STATUS_FULL 32
// (flag) CAPS-aware:
#define STATUS_CAPS_AWARE 64

list pending_connections; // [service, key, notification response channel]

refresh_services() {
	tell(llGetOwner(), C_CAPS, "status");
	
	integer ii = llGetInventoryNumber(INVENTORY_OBJECT);
	while(ii--) {
		string name = llGetInventoryName(INVENTORY_OBJECT, ii);
		integer hyphen = strpos(name, "-");
		if(~hyphen) {
			list namep = splitnulls(name, "-");
			string version = gets(namep, LAST);
			name = concat(delitem(namep, LAST), "-");
			integer si = index(services, llToLower(name));
			if(!~si)
				services = [llToLower(name), version, STATUS_STOWED] + services;
			
			#ifdef CAPS_TRACE
				echo("CAPS: Noted stowed service " + name + "-" + version);
			#endif
		}
	}
	
	integer si = count(services);
	while(si > 0) {
		si -= 3;
		integer service_state = geti(services, si + 2);
		if(service_state == STATUS_UNKNOWN || service_state == STATUS_STOWED) {
			string service = gets(services, si) + "-" + gets(services, si + 1);
			if(llGetInventoryType(service) != INVENTORY_OBJECT) {
				services = delrange(services, si, si + 2);
				echo("CAPS: removed dead service " + service);
			}
		}
	}
	
	#ifdef ENABLE_DATABASE
		setdbl("caps", ["service"], jsarray(services));
	#endif
	
	echo("@getinvworn:" + RLV_PATH + "=" + (string)C_RLV_STATUS);
}

finish_refresh_services() {
	#ifdef CAPS_TRACE
		echo("CAPS: Final services state: " + concat(services, "|"));
	#endif
	
	#ifdef ENABLE_DATABASE
		setdbl("caps", ["service"], jsarray(services));
	#endif
}

check_pending_caps_clients(string service_name) {
	integer pi;
	while(~(pi = index(pending_connections, service_name))) {
		// [service, key, notification response channel]
		key target = getk(pending_connections, pi + 1);
		integer rc = geti(pending_connections, pi + 2);
		pending_connections = delrange(pending_connections, pi, pi + 2);
		tell(target, rc, "ready " + service_name);
		#ifdef CAPS_TRACE
			echo("CAPS: Notifying waiting client " + (string)target + " on channel " + (string)rc);
		#endif
	}
}

default {
	state_entry() {
		llListen(C_CAPS, "", "", "");
		llListen(C_RLV_NOTIFY, "", "", "");
		llListen(C_RLV_STATUS, "", "", "");
		echo("@clear,notify:" + (string)C_RLV_NOTIFY + ";ed=add");
		#if defined(PROVISIONER_SERVICE_NAME) && defined(PROVISIONER_SERVICE_VERSION) && defined(PROVISIONER_SERVICE_CHANNEL)
			services = [PROVISIONER_SERVICE_NAME, PROVISIONER_SERVICE_VERSION, STATUS_ACTIVE];
		#else
			services = [];
		#endif
		refresh_services();
	}
	
	on_rez(integer w) {
		llResetScript();
	}
	
	listen(integer c, string n, key id, string m) {
		if(c == C_CAPS) {
			list argv = split(m, " ");
			string cmd = gets(argv, 0);
			if(cmd == "info") {
				integer rc = (integer)gets(argv, 1);
				
				list service_names = llList2ListStrided(services, 0, LAST, 3);
				list service_versions = llList2ListStrided(delitem(services, 0), 0, LAST, 3);
				list available_services = zip(service_names, service_versions);
				
				tell(id, rc, "avc " + jsobject([
					"platform", "CAPS-AV",
					"version", CAPS_AV_VERSION,
					"vendor", "NANOCOM Corporation",
					"service", jsobject(available_services)
				]));
			} else if(cmd == "service" && llGetOwnerKey(id) == llGetOwner()) {
				string service_name = gets(argv, 2);
				string status_text = gets(argv, 1);
				integer new_status = STATUS_CAPS_AWARE;
				
				if(status_text == "ready")
					new_status = new_status | STATUS_ACTIVE;
				else if(status_text == "busy")
					new_status = new_status | STATUS_ACTIVE | STATUS_FULL;
				else
					echo("CAPS Warning: Service " + n + " sent an unknown status message: " + m + ". Am I obsolete?");
				
				integer si = index(services, service_name);
				string service_version = "999"; // unknown, but probably better than anything we can offer
				list name_parts = split(n, "-");
				if(count(name_parts) > 1)
					service_version = gets(name_parts, LAST);
				
				if(~si) {
					string current_version = gets(services, si + 1);
					integer current_status = geti(services, si + 2);
					
					integer vcmp = version_compare(current_version, service_version);
					
					if(0 > vcmp) { // downgrade: service_version < current_version
						if(!(new_status & STATUS_FULL)) {
							tell(id, C_CAPS, "shutdown");
							echo("CAPS Warning: Terminated obsolete service HUD " + n);
						}
					} else {
						#ifdef CAPS_TRACE
						if(service_version > current_version)
							echo("CAPS: Found upgraded CAPS-aware service " + n);
						#endif
						services = alter(services, [service_version, new_status], si + 1, si + 2);
						if(!(new_status & STATUS_FULL)) {
							check_pending_caps_clients(service_name);
						}
					}
				} else {
					services += [service_name, service_version, new_status];
					#ifdef CAPS_TRACE
					if(service_version > current_version)
						echo("CAPS: Discovered CAPS-aware service " + n);
					#endif
					
					if(!(new_status & STATUS_FULL)) {
						check_pending_caps_clients(service_name);
					}
				}
				
				#ifdef ENABLE_DATABASE
					setdbl("caps", ["service"], jsarray(services));
				#endif
				
			} else if(cmd == "connect") {
				#ifdef CAPS_TRACE
					echo(m);
				#endif
				string service = gets(argv, 1);
				integer rc = (integer)gets(argv, 2);
				#if defined(PROVISIONER_SERVICE_NAME) && defined (PROVISIONER_SERVICE_VERSION) && defined(PROVISIONER_SERVICE_CHANNEL)
				if(service == PROVISIONER_SERVICE_NAME) {
					tell(id, rc, "ready " + PROVISIONER_SERVICE_NAME + " " + (string)llGetKey() + " " + (string)PROVISIONER_SERVICE_CHANNEL);
				} else 
				#endif
				{
					integer si = index(services, service);
					if(~si) {
						integer service_state = geti(services, si + 2);
						if(service_state & (STATUS_BOOTING | STATUS_DEPLOYING)) {
							tell(id, rc, "error " + service + " wait");
						} else if(service_state & (STATUS_STOWED | STATUS_DEPLOYED)) {
							pending_connections += [service, id, rc]; // [service, key, notification response channel]
							string service_version = gets(services, si + 1);
							string filename = service + "-" + service_version;
							string FULL_PATH = RLV_PATH + "/" + filename;
							if(service_state & STATUS_STOWED) {
								service_state = STATUS_DEPLOYING;
								#ifdef CAPS_TRACE
									echo("connect: deploying " + filename);
								#endif
								llGiveInventoryList(llGetOwner(), "#RLV/" + FULL_PATH, [filename]);
							} else {
								service_state = STATUS_BOOTING;
								#ifdef CAPS_TRACE
									echo("connect: booting " + filename);
								#endif
								echo("@attachallover:" + FULL_PATH + "=force");
							}
						} else if(service_state & STATUS_FULL) {
							tell(id, rc, "error " + service + " full");
						} else if(service_state & STATUS_ACTIVE) {
							#ifdef PROVISIONER_SERVICE_NAME
							if(service == PROVISIONER_SERVICE_NAME)
								tell(id, rc, "ready " + service + " " + (string)llGetLinkKey(LINK_ROOT) + " " + (string)PROVISIONER_SERVICE_CHANNEL);
							else
							#endif
								tell(id, rc, "ready " + service);
							
							// TODO: mechanism for self-informing
							// tell(llGetOwner(), C_CAPS, "client " + service + " " + (string)id + " " + (string)rc);
							
						} else if((service_state & STATUS_MASK) == STATUS_UNKNOWN) { // 0
							tell(id, rc, "error " + service + " unknown");
						}
						#ifdef CAPS_TRACE
							echo("connect: new service state " + (string)service_state);
						#endif
						services = alter(services, [service_state], si + 2, si + 2);
						#ifdef ENABLE_DATABASE
							setdbl("caps", ["service"], jsarray(services));
						#endif
					} else {
						tell(id, rc, "error " + service + " unsupported");
					}
				}				
			}
		} else if(c == C_RLV_NOTIFY) {
			#ifdef CHRN_TRACE
				echo("CHRN: " + m);
			#endif
			list argv = splitnulls(m, " ");
			string cmd = gets(argv, 0);
			if(cmd == "/attached" || cmd == "/detached") {
				refresh_services();
			} else if(cmd == "/accepted_in_rlv") {
				string path = gets(argv, 2);
				if(substr(path, 0, strlen(RLV_PATH)) == RLV_PATH + "/") {
					#ifdef CHRN_TRACE
						echo("CHRN: Deploy successful; rescanning inventory.");
					#endif
					refresh_services();
				}
			}
		} else if(c == C_RLV_STATUS) {
			if(m == "") {
				#ifdef CHRS_TRACE
					echo("CHRS: Nothing deployed yet.");
				#endif
			} else {
				#ifdef CHRS_TRACE
					echo("CHRS: " + m);
				#endif
				list deployments = split(m, ",");
				integer sti = count(deployments);
				while(sti--) {
					if(sti > 0) {
						string service_spec = gets(deployments, sti);
						integer flags_1 = (integer)substr(service_spec, -2, -2); // this folder
						integer flags_2 = (integer)substr(service_spec, -1, -1); // this folder and its subfolders
						integer flags = (integer)max([flags_1, flags_2]);
						string service_handle = delstring(service_spec, -3, -1);
						if(flags != 0) { // not empty
							list service_name_parts = splitnulls(service_handle, "-");
							string service_version = gets(service_name_parts, LAST);
							string service_name = concat(delitem(service_name_parts, LAST), "-");
							
							integer si = index(services, llToLower(service_name));
							
							integer status;
							if(flags > 1)
								status = (status & ~STATUS_MASK) | STATUS_ACTIVE;
							else
								status = (status & ~(STATUS_MASK | STATUS_FULL)) | STATUS_DEPLOYED;
							
							if(~si) {
								string previous_version = gets(services, si + 1);
								integer previous_status = geti(services, si + 2);
								integer vcmp = version_compare(previous_version, service_version);
								if(0 == vcmp) {
									services = alter(services, [status], si + 2, si + 2);
									#ifdef CHRS_TRACE
									if(status & STATUS_ACTIVE)
										echo("CHRS: Have active service " + service_name + " version " + service_version);
									else
										echo("CHRS: Have deployed service " + service_name + " version " + service_version);
									#endif
								} else if(0 < vcmp) {
									services = alter(services, [service_version, status], si + 1, si + 2);
									#ifdef CHRS_TRACE
									if(status & STATUS_ACTIVE)
										echo("CHRS: Discovered active service " + service_name + " with superior version " + service_version);
									else
										echo("CHRS: Discovered deployed service " + service_name + " with superior version " + service_version);
									#endif
								} else {
									if(status & STATUS_ACTIVE) {
										echo("CAPS Warning: obsolete service " + service_name + " version " + service_version + " is active; please detach at earliest convenience");
									}
								#ifdef CHRS_TRACE
									else
										echo("CHRS: Ignoring obsolete service " + service_name + " version " + service_version);
								#endif
									status = previous_status;
									service_version = previous_version;
								}
								
								#ifdef CHRS_TRACE
									if(status != previous_status)
										echo("CHRS: Status change for service " + service_name + " version " + service_version + ": "
											+ (string)previous_status + " -> " + (string)status);
								#endif
								
								if((status & STATUS_ACTIVE) && (previous_status & STATUS_BOOTING)) {
									check_pending_caps_clients(service_name);
								} else if(status == STATUS_DEPLOYED && previous_status == STATUS_DEPLOYING) {
									#ifdef CHRS_TRACE
										echo("CHRS: Deploy successful; progressing to boot");
									#endif
									status = STATUS_BOOTING;
									services = alter(services, [status], si + 2, si + 2);
									string FULL_PATH = RLV_PATH + "/" + service_handle;
									echo("@attachallover:" + FULL_PATH + "=force");
								}
							} else {
								services += [llToLower(service_name), service_version, status];
								#ifdef CHRS_TRACE
								if(status & STATUS_ACTIVE)
									echo("CHRS: Discovered active service " + service_name + " version " + service_version);
								else
									echo("CHRS: Discovered deployed service " + service_name + " version " + service_version);
								#endif
							}
						} else {
							#ifdef CHRS_TRACE
								echo("CHRS: Ignoring empty folder #RLV/~CAPS/" + service_handle);
							#endif
						}
					}
				}
				
				finish_refresh_services();
			}
		}
	}
}