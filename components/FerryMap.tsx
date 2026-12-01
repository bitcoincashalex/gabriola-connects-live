// Path: components/FerryMap.tsx
// Where the Gabriola ferries are right now: VesselFinder's free live AIS map, centred on the
// crossing between Nanaimo Harbour and Descanso Bay, with ship names on.
// Version: 1.0.0
// Date: 2026-12-01
//
// This is VesselFinder's own embed (the same map their aismap.js script writes), as a plain
// iframe so it works in React. Positions come from the ships' AIS transponders, so they can lag a
// minute or two. The map only takes scrolling and dragging after a tap ("click to activate"),
// so it doesn't trap the page when scrolling past it on a phone. Loaded lazily: it isn't
// fetched until it's near the screen.
// ferrycam.ca's map uses its own AIS receiver; its terms ask that the site isn't scraped, so we
// don't pull from it.
'use client';

import { Navigation, ExternalLink } from 'lucide-react';

// Halfway between Nanaimo Harbour (49.166, -123.931) and Descanso Bay (49.178, -123.857)
const LAT = 49.1725;
const LON = -123.894;
const ZOOM = 13;

const src =
  'https://www.vesselfinder.com/aismap?' +
  new URLSearchParams({
    zoom: String(ZOOM),
    lat: String(LAT),
    lon: String(LON),
    width: '100%',
    height: '400',
    names: 'true',
    track: 'false',
    fleet: 'false',
    fleet_name: 'false',
    fleet_hide_old_positions: 'false',
    clicktoact: 'true',
    store_pos: 'false',
    ra: 'https://www.gabriolaconnects.ca/ferry',
  }).toString();

export default function FerryMap() {
  return (
    <section aria-labelledby="ferry-map" className="bg-white border border-[#E3DCCF] rounded-2xl p-4">
      <h2 id="ferry-map" className="flex items-center gap-2 text-xs font-bold uppercase tracking-wide text-[#5B6660] mb-3">
        <Navigation className="w-4 h-4" aria-hidden="true" />
        Where the ferries are now
      </h2>

      <div className="w-full overflow-hidden rounded-xl bg-[#EFEAE0]">
        <iframe
          title="Live map of ships between Nanaimo Harbour and Gabriola, from VesselFinder"
          src={src}
          width="100%"
          height="400"
          loading="lazy"
          className="block w-full border-0"
          referrerPolicy="strict-origin-when-cross-origin"
        />
      </div>

      <p className="text-xs text-[#5B6660] mt-3 flex flex-wrap items-center gap-x-1">
        Tap the map to move or zoom it. The Gabriola ferries show as ISLAND SARLEQUUN and ISLAND
        XWSALUXUL. Live positions from ship transponders (AIS), which can lag a minute or two. Map:
        <a
          href="https://www.vesselfinder.com"
          target="_blank"
          rel="noopener noreferrer"
          className="inline-flex items-center gap-0.5 underline hover:text-[#1F2A24]"
        >
          VesselFinder<ExternalLink className="w-3 h-3" aria-hidden="true" />
        </a>
      </p>
    </section>
  );
}
