// Elenco app dell'HUB. Per aggiungerne una: copia una riga e cambia i campi.
// area: "staff" (tutti) | "admin" (solo amministrazione)
// mode: "inside" = si apre dentro l'HUB | "browser" = si apre nel browser (pagine Google che richiedono l'account)
window.HUB_APPS = [
  { id: "consulenze", area: "staff", mode: "inside", name: "Consulenze", sub: "Orari liberi e prenotazioni",
    url: "consulenze/", icon: "calendar" },
  { id: "effeore", area: "staff", mode: "inside", name: "EffeOre", sub: "Ore, PT, schede, pulizie",
    url: "https://andreadamo.github.io/effeore/", icon: "clock" },
  { id: "merch-staff", area: "staff", mode: "inside", name: "Merch Staff", sub: "Scanner, prenotazioni, etichette",
    url: "https://andreadamo.github.io/effestudio-merch/staff.html", icon: "scan" },
  { id: "merch-dash", area: "admin", mode: "inside", name: "Dashboard Merch", sub: "Incassi e magazzino",
    url: "https://andreadamo.github.io/effestudio-merch/dashboard.html", icon: "chart" },
  { id: "merch-cat", area: "staff", mode: "inside", name: "Catalogo Merch", sub: "Pagina prenotazione clienti",
    url: "https://andreadamo.github.io/effestudio-merch/", icon: "shirt" },
  { id: "merch-guida", area: "staff", mode: "inside", name: "Guida Merch", sub: "Vendita e incasso",
    url: "https://andreadamo.github.io/effestudio-merch/staff.html#guida", icon: "book" },
  { id: "prezzi", area: "staff", mode: "inside", name: "Prezziario", sub: "Listino servizi e promo",
    url: "prezzi.html", icon: "tag" },
  { id: "pulizie", area: "staff", mode: "inside", name: "Check Pulizie", sub: "I tuoi compiti di oggi",
    url: "pulizie/staff.html", icon: "broom" },

  { id: "effeore-admin", area: "admin", mode: "inside", name: "EffeOre Amministrazione", sub: "Compensi ed export commercialista",
    url: "https://andreadamo.github.io/effeore/dashboard.html", icon: "euro" },
  { id: "incasso", area: "admin", mode: "inside", name: "Nuovo incasso", sub: "Registra pagamenti da telefono",
    url: "https://andreadamo.github.io/effestudio-contabilita/incasso.html", icon: "euro" },
  { id: "contabilita", area: "admin", mode: "inside", name: "Contabilità", sub: "Console entrate, uscite, compensi",
    url: "https://andreadamo.github.io/effestudio-contabilita/", icon: "ledger" },
  { id: "cassa", area: "admin", mode: "inside", name: "Cassa 12 mesi", sub: "Liquidità, scadenze, allerta art. 3",
    url: "https://andreadamo.github.io/effestudio-contabilita/cassa.html", icon: "trend" },
  { id: "orari", area: "admin", mode: "inside", name: "Orari Trainer", sub: "Turni e assenze",
    url: "https://andreadamo.github.io/effestudio-orari/", icon: "calendar" },
  { id: "pulizie-admin", area: "admin", mode: "inside", name: "Monitoraggio Pulizie", sub: "Chi ha pulito, chi ha controllato, multe",
    url: "pulizie/", icon: "broom" }
];

// Verifica PIN amministrazione: usa lo stesso PIN amministrazione di EffeOre (controllo sul server)
window.HUB_ADMIN_API = "https://script.google.com/macros/s/AKfycby2-JgsaMQVF-f3jEAjULepaHx2EhQhhxUeUtY5adDkFz63BIuW3EhFmQUvoFMmrmZfGw/exec";

// Ping leggeri all'apertura dell'HUB per "svegliare" i server Google (max 1 volta ogni 4 minuti)
window.HUB_WARM = [
  { url: window.HUB_ADMIN_API, fn: "api_adminCheck", args: [""] },
  { url: "https://script.google.com/macros/s/AKfycbzgTEpdtI1jabH6RbtaIIKm_VOCNylglYhjlqejuFf-t4uKW4h-4GRA3Rgyh0idkbf3/exec", fn: "api_catalogo" },
  { url: "https://script.google.com/macros/s/AKfycbw5F0wFet3LpyKTK3vWePLv9x3NWueH6OQAeRC4oe17y-_BIg8tezo1nneyVL6P1C1DqA/exec", fn: "api_check" }
];
