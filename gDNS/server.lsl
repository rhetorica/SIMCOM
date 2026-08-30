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

#include <utils.lsl>
#include <objects.lsl>
#include <gdns.lsl>

default {
	state_entry() {
		llListen(GRID_DNS_CHANNEL, "", "", "");
	}
	
	listen(integer c, string n, key id, string m) {
		list args = gdSplit(m);
		if(gets(args, 0) != "gDNS")
			return;
		integer their_version = (integer)gets(args, 1);
		string cmd = gets(args, 2);
		
	}
}