// The countries, clubs and players of games/2/soccer.asm. Used by draw-soccer.mjs. All clubs and players are
// invented, and so are the towns. Any likeness to a real one is chance: change it here.

/**
 * A club: its name, three letters for the scoreboard, how good it is (0 to 99), its shirt's colors and pattern,
 * its shorts and socks, the main color of its second shirt, and what its crest shows.
 */
const club = (name, short, strength, first, second, pattern, shorts, socks, away, shape, charge) => ({ name, short, strength, first, second, pattern, shorts, socks, away, shape, charge });

const [W, K, R, B, N, S, G, Y, O, P, M, T, E, F] = ["#f4f4f4", "#20202c", "#d02030", "#2050c8", "#142a66", "#70b8f0", "#188848", "#f8d028", "#f07820", "#6a30a0", "#801830", "#18a0a0", "#8c90a0", "#e878b0"];

export const COUNTRIES = [
  {
    name: "England", leagues: ["Crown League", "Shield League"], people: 0,
    clubs: [
      [
        club("Kingsmere United", "KIN", 86, R, W, "PLAIN", W, R, N, "SHIELD", "CROWN"),
        club("Ravensport City", "RAV", 84, S, W, "PLAIN", W, S, K, "ROUND", "BIRD"),
        club("Aldermoor Athletic", "ALD", 81, W, N, "PLAIN", N, W, Y, "SHIELD", "TREE"),
        club("Blackwater FC", "BLA", 80, K, W, "STRIPES", K, K, T, "ROUND", "WAVES"),
        club("Thornbridge Rovers", "THO", 77, B, W, "HALVES", W, B, R, "SHIELD", "BRIDGE"),
        club("Harbourne Albion", "HAR", 76, N, W, "STRIPES", N, N, O, "SHIELD", "ANCHOR"),
        club("Eastmarch Town", "EAS", 74, Y, K, "PLAIN", K, Y, B, "DIAMOND", "SUN"),
        club("Crownfield Wanderers", "CRO", 73, O, K, "PLAIN", K, O, W, "SHIELD", "WHEEL"),
        club("Fernwick United", "FER", 72, G, K, "SASH", K, G, W, "PENNANT", "FLOWER"),
        club("Silverdale Rangers", "SIL", 71, B, W, "HOOPS", W, R, E, "SHIELD", "PEAK"),
        club("Merrowdown City", "MER", 69, M, S, "SIDES", W, S, Y, "ROUND", "TOWER"),
        club("Foxholt Town", "FOX", 68, R, W, "SASH", W, R, G, "PENNANT", "FOX"),
      ],
      [
        club("Copperton Iron", "COP", 66, M, S, "YOKE", S, M, W, "SHIELD", "HAMMER"),
        club("Greywater Athletic", "GRE", 65, W, K, "BAND", K, W, R, "ROUND", "WAVES"),
        club("Ashcombe Vale", "ASH", 64, P, W, "PLAIN", W, P, Y, "SHIELD", "TREE"),
        club("Dunmere Borough", "DUN", 63, R, K, "STRIPES", K, R, S, "SHIELD", "TOWER"),
        club("Ironvale Works", "IRO", 62, K, O, "SIDES", K, O, W, "DIAMOND", "WHEEL"),
        club("Larkstone Rovers", "LAR", 61, B, Y, "PLAIN", Y, B, G, "ROUND", "BIRD"),
        club("Oxmoor City", "OXM", 60, Y, B, "CENTER", B, Y, W, "SHIELD", "BRIDGE"),
        club("Fenwick Park", "FEN", 59, G, W, "HOOPS", W, G, P, "PENNANT", "TREE"),
        club("Hollowell Town", "HOL", 58, S, M, "PLAIN", M, S, W, "SHIELD", "BELL"),
        club("Pennywell United", "PEN", 57, W, R, "SASH", R, W, N, "ROUND", "STAR"),
        club("Saltmarsh Victoria", "SAL", 56, T, W, "HALVES", K, T, O, "SHIELD", "FISH"),
        club("Bramblewick", "BRA", 55, F, K, "PLAIN", K, F, W, "DIAMOND", "FLOWER"),
      ],
    ],
  },
  {
    name: "Spain", leagues: ["Liga Corona", "Liga Plata"], people: 1,
    clubs: [
      [
        club("Real Valdoria", "VAL", 88, W, P, "PLAIN", W, W, N, "ROUND", "CROWN"),
        club("Atlético Miraval", "MIR", 84, R, W, "STRIPES", B, R, K, "SHIELD", "TOWER"),
        club("Unión Costaverde", "UCO", 82, G, W, "STRIPES", W, G, O, "SHIELD", "PALM"),
        club("Deportivo Ríosol", "RIO", 79, B, M, "HALVES", B, B, Y, "ROUND", "SUN"),
        club("Sporting Castelar", "CAS", 77, Y, B, "PLAIN", B, Y, W, "SHIELD", "TOWER"),
        club("Racing Monteluz", "MON", 76, W, G, "SASH", W, G, R, "SHIELD", "PEAK"),
        club("CF Puertoblanco", "PUE", 74, W, B, "HOOPS", B, W, O, "ROUND", "ANCHOR"),
        club("Real Sierranova", "SIE", 73, S, W, "STRIPES", W, S, R, "ROUND", "PEAK"),
        club("Olímpico Torremar", "TOR", 71, K, R, "SIDES", K, R, W, "DIAMOND", "FLAME"),
        club("Club Valdeluna", "LUN", 70, N, Y, "BAND", N, N, W, "SHIELD", "MOON"),
        club("Atlético Cienfuentes", "CIE", 69, M, W, "PLAIN", M, M, S, "SHIELD", "WAVES"),
        club("Deportivo Almazul", "AZU", 68, B, W, "THIN", W, B, Y, "PENNANT", "STAR"),
      ],
      [
        club("Unión Olivares", "OLI", 66, G, K, "PLAIN", K, G, W, "SHIELD", "TREE"),
        club("CF Peñarroja", "PEN", 65, R, Y, "CENTER", R, Y, W, "SHIELD", "PEAK"),
        club("Real Campoalto", "CAM", 64, P, W, "HALVES", W, P, Y, "ROUND", "CROWN"),
        club("Sporting Riomayor", "MAY", 63, S, N, "HOOPS", N, S, O, "SHIELD", "BRIDGE"),
        club("Racing Villaserena", "SER", 62, W, K, "TIP", K, W, R, "DIAMOND", "WHEEL"),
        club("CD Montefrío", "FRI", 61, T, W, "PLAIN", W, T, M, "SHIELD", "PEAK"),
        club("Atlético Salinera", "SAL", 60, W, R, "STRIPES", R, W, B, "ROUND", "FISH"),
        club("Club Brisamar", "BRI", 59, Y, G, "SASH", G, Y, P, "PENNANT", "WAVES"),
        club("UD Arenalejo", "ARE", 58, O, W, "PLAIN", W, O, N, "SHIELD", "PALM"),
        club("CF Molinarte", "MOL", 57, B, R, "CHECKS", B, B, W, "ROUND", "WHEEL"),
        club("Olímpico Vegasol", "VEG", 56, Y, R, "PLAIN", R, Y, T, "ROUND", "SUN"),
        club("Deportivo Lagoseco", "LAG", 55, M, G, "HALVES", W, M, S, "SHIELD", "BELL"),
      ],
    ],
  },
  {
    name: "Germany", leagues: ["Kaiserliga", "Ritterliga"], people: 2,
    clubs: [
      [
        club("FC Falkenburg", "FAL", 88, R, W, "THIN", R, R, W, "ROUND", "BIRD"),
        club("TSV Adlerstadt", "ADL", 83, Y, K, "PLAIN", K, Y, W, "ROUND", "BIRD"),
        club("VfL Eisenhafen", "EIS", 80, B, W, "PLAIN", W, B, G, "SHIELD", "ANCHOR"),
        club("SC Nordlicht", "NLI", 79, W, G, "BAND", G, W, K, "DIAMOND", "STAR"),
        club("SV Donnerberg", "DON", 77, K, Y, "SIDES", K, K, W, "SHIELD", "FLAME"),
        club("Eintracht Silberwald", "SIW", 75, E, K, "STRIPES", K, K, R, "ROUND", "TREE"),
        club("VfR Grauenfels", "GRA", 74, W, R, "CENTER", R, W, B, "SHIELD", "PEAK"),
        club("Fortuna Lindental", "LIN", 73, R, W, "PLAIN", W, R, N, "ROUND", "FLOWER"),
        club("TuS Hohenbruch", "HOH", 71, N, S, "HOOPS", N, S, O, "SHIELD", "BRIDGE"),
        club("1. FC Weidenau", "WEI", 70, M, W, "PLAIN", W, M, Y, "ROUND", "WHEEL"),
        club("Viktoria Sternau", "STE", 69, B, Y, "SASH", B, Y, W, "PENNANT", "STAR"),
        club("SC Moorhausen", "MOO", 67, G, W, "CHECKS", W, G, P, "SHIELD", "FROG"),
      ],
      [
        club("FC Rabenstein", "RAB", 66, K, R, "HALVES", K, R, W, "SHIELD", "BIRD"),
        club("TSV Kaltenbrunn", "KAL", 65, S, W, "PLAIN", W, S, M, "ROUND", "WAVES"),
        club("SV Wolfsgrund", "WOL", 64, G, K, "STRIPES", K, G, Y, "SHIELD", "FOX"),
        club("VfL Seefelden", "SEE", 63, T, W, "HOOPS", W, T, R, "ROUND", "FISH"),
        club("Germania Altmoor", "ALT", 62, W, K, "THIN", K, W, O, "DIAMOND", "TOWER"),
        club("SpVgg Tannenau", "TAN", 61, G, Y, "YOKE", G, G, W, "SHIELD", "TREE"),
        club("FC Birkenwald", "BIR", 60, W, G, "STRIPES", W, W, B, "SHIELD", "TREE"),
        club("TuS Kupferau", "KUP", 59, O, N, "PLAIN", N, O, W, "ROUND", "HAMMER"),
        club("VfB Löwental", "LOW", 58, Y, B, "HALVES", B, Y, R, "SHIELD", "CROWN"),
        club("SV Windheide", "WIN", 57, S, R, "SIDES", R, S, K, "PENNANT", "BIRD"),
        club("Concordia Bergstett", "BER", 56, P, Y, "PLAIN", P, Y, W, "ROUND", "PEAK"),
        club("SC Mühlengrund", "MUH", 55, R, B, "HOOPS", B, R, W, "SHIELD", "WHEEL"),
      ],
    ],
  },
  {
    name: "Italy", leagues: ["Serie Imperiale", "Serie Cadetta"], people: 3,
    clubs: [
      [
        club("AC Montecorvo", "MCO", 85, R, K, "STRIPES", W, K, W, "ROUND", "BIRD"),
        club("Virtus Serravento", "SRV", 84, B, K, "STRIPES", K, K, W, "ROUND", "STAR"),
        club("US Portofosco", "POR", 82, S, W, "PLAIN", W, S, R, "ROUND", "ANCHOR"),
        club("AS Castelrosso", "CRS", 79, M, Y, "PLAIN", M, M, W, "SHIELD", "TOWER"),
        club("SS Acquanera", "ACQ", 78, K, W, "STRIPES", W, K, Y, "DIAMOND", "WAVES"),
        club("Aurora Fiorvento", "FIO", 76, T, W, "PLAIN", T, T, W, "DIAMOND", "FLOWER"),
        club("Juvenia Pontalto", "PON", 74, W, S, "SASH", W, W, N, "SHIELD", "BRIDGE"),
        club("AC Lunamare", "LUM", 73, S, N, "BAND", N, S, O, "ROUND", "MOON"),
        club("US Roccabruna", "ROC", 71, O, G, "HALVES", K, O, W, "SHIELD", "PEAK"),
        club("Olimpia Sanfiore", "SAN", 70, G, W, "STRIPES", K, G, R, "SHIELD", "FLAME"),
        club("FC Collealto", "COL", 69, R, B, "HALVES", B, R, W, "PENNANT", "PEAK"),
        club("Aurora Valtorre", "VTO", 68, Y, B, "PLAIN", B, Y, W, "SHIELD", "TOWER"),
      ],
      [
        club("Pro Vallescura", "PRO", 66, W, K, "HALVES", K, W, R, "SHIELD", "TREE"),
        club("AS Marelunga", "MAR", 65, T, O, "PLAIN", W, T, P, "ROUND", "FISH"),
        club("US Torreforte", "TFO", 64, M, S, "HOOPS", S, M, W, "SHIELD", "TOWER"),
        club("AC Ventomare", "VEN", 63, G, O, "SIDES", K, G, W, "ROUND", "WAVES"),
        club("SS Pietraviva", "PIE", 62, R, W, "CHECKS", W, R, B, "SHIELD", "HAMMER"),
        club("Virtus Ombrosa", "OMB", 61, N, R, "SASH", N, N, W, "DIAMOND", "MOON"),
        club("Aurora Selvapiana", "SEL", 60, G, W, "CENTER", W, G, Y, "SHIELD", "TREE"),
        club("US Borgonero", "BOR", 59, K, Y, "HOOPS", K, Y, W, "ROUND", "BELL"),
        club("FC Rivascura", "RIV", 58, B, W, "TIP", W, B, O, "SHIELD", "WAVES"),
        club("Olimpia Fontelata", "FON", 57, W, B, "THIN", B, W, G, "ROUND", "FLOWER"),
        club("AS Querciabella", "QUE", 56, Y, G, "STRIPES", G, Y, W, "SHIELD", "TREE"),
        club("US Solemare", "SOL", 55, Y, M, "PLAIN", M, Y, S, "PENNANT", "SUN"),
      ],
    ],
  },
];

/** Family names by country, and then those of players from elsewhere. Common ones, so that nobody is meant. */
export const NAMES = [
  "Ashdown Barlow Beckley Birch Blackett Bramley Brindle Calder Carrow Chilton Clegg Colby Corley Cragg Dalby Denholm Draycott Dunmore Eastham Ellwood Fairley Farrow Fenton Garside Gilroy Goss Hadley Halden Harker Hartnell Haywood Holroyd Hurst Ingram Jessop Keating Kerridge Langton Leadley Lockett Marlow Mercer Milburn Nettle Norcott Oakes Ormond Padley Penrose Pickard Quill Radley Redfern Rowntree Sedgwick Shipley Stanwick Tanner Thackery Tolley Underhill Wadley Wexford Whitlock Winslow Yardley".split(" "),
  "Abascal Aldana Alcázar Araujo Arroyo Barrios Bellido Bermejo Caballero Calvo Carranza Castaño Cordero Cuesta Delgado Durán Encinas Escudero Espino Fuentes Galindo Gallardo Garrido Heredia Herrero Ibarra Jurado Lozano Lucena Machado Manzano Mejía Merino Montalvo Moya Narváez Navas Ocaña Olmedo Otero Pacheco Paredes Pastor Peralta Quintana Rebollo Requena Rincón Robledo Roldán Salcedo Santana Serrano Soler Tejada Toledano Urbina Valderrey Vega Vela Vicario Villalba Yuste Zamora Zurita".split(" "),
  "Ahrens Albrecht Bachmann Baumann Behrens Böhm Brandt Buchholz Dietrich Drexler Eberhart Eckert Engel Falk Fiedler Förster Frank Gerlach Grimm Haas Hartmann Heinrich Helbig Hofer Jansen Jäger Kaiser Keller Kirsch Köhler Kraft Krüger Lang Lehmann Lindner Lorenz Maurer Menzel Metzger Neubert Nowak Ostermann Pfeiffer Pohl Rauch Reinhardt Richter Ritter Sauer Schade Schäfer Schreiber Seidel Sommer Stahl Steiner Thoma Ullrich Vogt Wagner Weiss Wendt Winkler Ziegler Zimmer".split(" "),
  "Agostini Albanese Amato Barone Basile Bellini Benedetti Bianco Bruni Calabrese Caputo Carbone Caruso Castelli Cattaneo Colombo Conti Coppola Costa Damiani Donati Esposito Fabbri Farina Ferrante Ferri Fontana Franchi Gallo Gatti Gentile Giordano Grasso Greco Grimaldi Leone Lombardi Longo Mancuso Marchetti Mariani Marino Martinelli Milani Monti Morelli Negri Orlando Palumbo Parisi Pellegrini Pini Ricci Rinaldi Riva Romano Rosetti Sala Santoro Serra Silvestri Testa Valentini Vitale Zanetto".split(" "),
  "Abebe Adeyemi Amadi Andersen Asante Balogun Bakker Bergström Boakye Camara Cissé Dahl Danso Demir Diallo Dubois Duarte Eriksen Faye Ferreira Fofana Girard Haidara Hassan Horváth Ito Jansson Kouassi Kaya Kim Koné Kovač Kowal Kuyper Laurent Lefevre Lind Mbele Mensah Moreau Nakata Ndiaye Nilsen Novák Okafor Okoro Olsen Owusu Park Pereira Petrov Pinto Popescu Rocha Sato Silva Sissoko Tanaka Tavares Touré Traoré Van Dorn Videira Visser Yilmaz".replace("Van Dorn", "Van_Dorn").split(" ").map((name) => name.replace("_", " ").replace("č", "c")),
];
