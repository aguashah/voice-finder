#!/usr/bin/env python3
"""One-off (v0.8): splits the Latin genre into sections and adds songs to each.
Ranges and keys are estimates from the recordings (verified: false), like the rest of the catalog.
Run once:  python3 scripts/latin_split.py
"""
import json, os, re, unicodedata

PATH = os.path.join(os.path.dirname(__file__), "..", "VoiceFinder", "Resources", "songs.json")
SOURCE = "Estimated from the original recording; not yet checked against a score."

SUBS = [
    ("reggaeton", "Reggaetón", "🔥"),
    ("bachata", "Bachata", "🌹"),
    ("cumbia", "Cumbia & Vallenato", "🪗"),
    ("salsa", "Salsa & Merengue", "🎺"),
    ("latinpop", "Latin Pop", "✨"),
    ("regional", "Regional Mexicano", "🤠"),
    ("bolero", "Boleros & Trova", "🌙"),
    ("rockesp", "Rock en Español", "🎸"),
]

EXISTING = {
    "reggaeton": "despacito dakiti titi-me-pregunto me-porto-bonito felices-los-4 hawai provenza bichota con-altura "
                 "calma vente-pa-ca quevedo echa-pa-lla sobrio",
    "bachata": "bachata-rosa burbujas-de-amor propuesta-indecente obsesion",
    "cumbia": "bidi-bidi-bom-bom como-la-flor la-bicicleta fruta-fresca la-gota-fria bailar-contigo si-antes-te-hubiera",
    "salsa": "vivir-mi-vida valio-la-pena ahora-quien te-conozco-bien pedro-navaja idilio lloraras aguanile el-cantante "
             "rebelion la-vida-es-un-carnaval quimbara bemba-colora suavemente guantanamera chan-chan",
    "regional": "cielito-lindo el-rey volver-volver mujeres-divinas querida el-noa-noa asi-fue hasta-que-te-conoci "
                "amor-eterno cucurrucucu paloma-negra la-llorona la-media-vuelta la-bamba lady-gaga ella-baila-sola "
                "tu-carcel si-no-te-hubieras-ido si-nos-dejan",
    "bolero": "besame-mucho sabor-a-mi quizas contigo-aprendi somos-novios historia-de-un-amor sin-ti perfidia "
              "dos-gardenias moliendo-cafe ojala gracias-a-la-vida el-triste almohada gavilan",
    "rockesp": "flaca corazon-espinado rayando-el-sol clavado-en-un-bar labios-compartidos vivir-sin-aire oye-mi-amor "
               "mariposa-traicionera en-el-muelle eres-cafe la-flaca lamento-boliviano de-musica-ligera "
               "persiana-americana te-quiero-hombres-g devuelveme la-camisa-negra",
}

# title | artist | low | high | difficulty | key
NEW = {
"reggaeton": """
Gasolina|Daddy Yankee|C3|G3|1|C minor
Lo Que Pasó, Pasó|Daddy Yankee|B2|F♯3|1|B minor
Rompe|Daddy Yankee|C3|G3|1|C minor
Limbo|Daddy Yankee|D3|A4|2|D minor
Dura|Daddy Yankee|C♯3|F♯4|2|F♯ minor
Con Calma|Daddy Yankee & Snow|B2|E4|1|E minor
Ginza|J Balvin|C3|G4|2|C minor
Mi Gente|J Balvin & Willy William|B2|E4|1|E minor
Ay Vamos|J Balvin|C♯3|F♯4|2|F♯ minor
Safari|J Balvin|D3|G4|2|G minor
Rojo|J Balvin|C3|F4|2|F minor
Danza Kuduro|Don Omar & Lucenzo|C3|G4|2|C minor
Dile|Don Omar|B2|F♯4|2|B minor
Salió el Sol|Don Omar|C3|G4|2|C minor
Taboo|Don Omar|C♯3|F♯4|2|F♯ minor
Pobre Diabla|Don Omar|C3|F4|1|F minor
Atrévete-te-te|Calle 13|A2|D4|1|D minor
Tusa|Karol G & Nicki Minaj|G3|C5|2|C minor
Ahora Me Llama|Karol G & Bad Bunny|A3|D5|2|D minor
Mamiii|Becky G & Karol G|A3|D5|2|D minor
Sin Pijama|Becky G & Natti Natasha|A3|D5|2|A minor
Mayores|Becky G & Bad Bunny|G3|C5|2|G minor
Yo Perreo Sola|Bad Bunny|B2|E4|1|E minor
Safaera|Bad Bunny, Jowell & Randy, Ñengo Flow|A2|D4|2|A minor
Callaíta|Bad Bunny & Tainy|B2|E4|1|E minor
Moscow Mule|Bad Bunny|B2|F♯4|2|B minor
Neverita|Bad Bunny|B♭2|E♭4|1|E♭ minor
Monaco|Bad Bunny|A2|D4|1|D minor
Todo de Ti|Rauw Alejandro|D3|A4|2|D minor
Desesperados|Rauw Alejandro & Chencho Corleone|C♯3|G♯4|2|C♯ minor
Baila Baila Baila|Ozuna|C3|G4|2|C minor
Te Boté|Nio García, Casper, Darell, Nicky Jam, Ozuna & Bad Bunny|B2|E4|1|E minor
El Perdón|Nicky Jam & Enrique Iglesias|C♯3|G♯4|2|C♯ minor
Hasta el Amanecer|Nicky Jam|C3|G4|2|C minor
X (Equis)|Nicky Jam & J Balvin|B2|E4|1|E minor
Travesuras|Nicky Jam|C3|F4|1|F minor
La Bebé (Remix)|Yng Lvcas & Peso Pluma|A2|D4|1|D minor
Gata Only|FloyyMenor & Cris MJ|A2|D4|1|A minor
Bandido|Myke Towers & Juhn|B2|E4|1|E minor
Lala|Myke Towers|A2|E4|1|A minor
Shakira: Bzrp Music Sessions, Vol. 53|Bizarrap & Shakira|A3|D5|2|D minor
Ella Quiere Beber|Anuel AA|B2|E4|1|E minor
China|Anuel AA, Daddy Yankee, Karol G, Ozuna & J Balvin|B2|F♯4|2|B minor
Ignorantes|Bad Bunny & Sech|C3|G4|2|C minor
Otro Trago|Sech|B2|E4|1|E minor
""",
"bachata": """
Eres Mía|Romeo Santos|E3|B4|2|E minor
Imitadora|Romeo Santos|E3|A4|2|A minor
Odio|Romeo Santos & Drake|D3|A4|2|D minor
Hilito|Romeo Santos|E3|B4|2|E minor
La Diabla|Romeo Santos|E3|A4|2|A minor
Yo También|Romeo Santos & Marc Anthony|D3|A4|2|D minor
Promise|Romeo Santos & Usher|E3|B4|3|E minor
Sobredosis|Romeo Santos & Ozuna|E3|B4|2|B minor
Necio|Romeo Santos & Santana|E3|A4|2|A minor
Debate de 4|Romeo Santos|D3|A4|2|D minor
Un Beso|Aventura|E3|B4|2|E minor
Dile al Amor|Aventura|E3|A4|2|A minor
El Malo|Aventura|D3|A4|2|D minor
Mi Corazoncito|Aventura|E3|B4|2|E minor
Los Infieles|Aventura|D3|A4|2|D minor
Cuando Volverás|Aventura|E3|B4|2|E minor
Ella y Yo|Aventura & Don Omar|C♯3|A4|2|A major
Llévame Contigo|Romeo Santos|E3|A4|2|A minor
Bachata en Fukuoka|Juan Luis Guerra|C3|F4|1|F major
Te Regalo Amores|Juan Luis Guerra|C3|F4|1|C major
Carta de Amor|Juan Luis Guerra|C3|E4|1|C major
Frío, Frío|Juan Luis Guerra|C3|F4|1|F major
Estrellitas y Duendes|Juan Luis Guerra|D3|G4|2|G major
Como Abeja al Panal|Juan Luis Guerra|C3|G4|2|C major
Corazón Sin Cara|Prince Royce|D3|A4|2|D major
Stand by Me|Prince Royce|D3|G4|1|G major
Darte un Beso|Prince Royce|E3|A4|2|A major
Las Cosas Pequeñas|Prince Royce|D3|G4|1|D major
Incondicional|Prince Royce|D3|A4|2|D major
Deja Vu|Prince Royce & Shakira|D3|A4|2|D minor
El Clavo|Prince Royce|D3|A4|2|D minor
Ay, Dios Mío!|Karol G|A3|D5|2|A minor
Eres Mi Todo|Monchy & Alexandra|C3|G4|2|G major
Hoja en Blanco|Monchy & Alexandra|C3|G4|2|C major
Dos Locos|Monchy & Alexandra|C3|F4|1|F major
Amor de Cabaret|Luis Segura|C3|F4|1|F minor
Voy Pa'llá|Antony Santos|D3|G4|2|G minor
Volví|Aventura & Bad Bunny|D3|A4|2|D minor
Vale la Pena|Juan Luis Guerra|C3|F4|1|F major
""",
"cumbia": """
La Pollera Colorá|Traditional (Wilson Choperena)|C3|F4|1|F major
Cumbia Sobre el Río|Celso Piña|A2|D4|1|D minor
La Cumbia Sampuesana|Traditional|C3|F4|1|C major
Los Caminos de la Vida|Los Diablitos|C3|F4|1|F major
Tiburón a la Vista|Los Ángeles Azules|C3|F4|1|C major
Cómo Te Voy a Olvidar|Los Ángeles Azules|C3|G4|1|C minor
Mis Sentimientos|Los Ángeles Azules & Ximena Sariñana|A3|D5|2|A minor
El Listón de Tu Pelo|Los Ángeles Azules|C3|F4|1|F minor
Amor a Primera Vista|Los Ángeles Azules, Belinda & Lalo Ebratt|G3|C5|2|C minor
17 Años|Los Ángeles Azules|C3|F4|1|F minor
La Cumbia del Mole|Lila Downs|A3|D5|2|D minor
Baila Esta Cumbia|Selena|A3|D5|2|A minor
Techno Cumbia|Selena|A3|D5|2|D minor
La Carcacha|Selena|A3|C5|2|C major
Amor Prohibido|Selena|A3|D5|2|D minor
El Chico del Apartamento 512|Selena|A3|D5|2|A minor
La Danza de los Mirlos|Los Mirlos|C3|F4|1|F minor
Colegiala|Rodolfo y su Tipica RA7|C3|F4|1|C major
Ojitos Hechiceros|Grupo 5|C3|F4|1|F major
Motor y Motivo|Grupo 5|C3|G4|2|C minor
Cariñito|Los Hijos del Sol|C3|F4|1|F minor
Juana la Cubana|Fito Olivares|C3|F4|1|C major
Una Cerveza|Rafaga|C3|F4|1|F minor
Fuego|Kumbia Kings|B2|E4|1|E minor
Azúcar|Carlos Vives|A2|D4|1|D major
Volví a Nacer|Carlos Vives|A2|E4|1|E major
La Tierra del Olvido|Carlos Vives|A2|D4|1|D major
Pa' Mayté|Carlos Vives|B2|E4|1|E major
Matilde Lina|Carlos Vives|A2|D4|1|D major
Robarte un Beso|Carlos Vives & Sebastián Yatra|C3|G4|2|G major
Ay Hombre|Jorge Celedón|B2|E4|1|E major
La Plata|Diomedes Díaz|A2|D4|1|D major
Mi Primera Cana|Diomedes Díaz|A2|D4|1|D major
Sin Medir Distancias|Diomedes Díaz|A2|E4|1|E major
El Santo Cachón|Los Embajadores Vallenatos|A2|D4|1|D major
Nadie es Eterno|Gilda|A3|D5|2|A minor
Fuiste|Gilda|A3|D5|2|D minor
No Me Arrepiento de Este Amor|Gilda|A3|D5|2|D minor
""",
"salsa": """
Oye Como Va|Tito Puente|C3|F4|1|A minor
Que Locura Enamorarme de Ti|Eddie Santiago|D3|A4|2|D minor
Tú Me Vuelves Loco|Frankie Ruiz|D3|A4|2|A minor
Mi Libertad|Frankie Ruiz|D3|A4|2|D minor
Desnúdate Mujer|Frankie Ruiz|D3|A4|2|A minor
Conciencia|Gilberto Santa Rosa|D3|A4|2|A minor
Vivir Lo Nuestro|Marc Anthony & La India|D3|A4|3|D minor
Hasta Ayer|Marc Anthony|E3|A4|2|A minor
Y Hubo Alguien|Marc Anthony|E3|B4|3|E minor
Contra la Corriente|Marc Anthony|E3|A4|2|A minor
Brujería|El Gran Combo de Puerto Rico|D3|G4|2|G minor
Un Verano en Nueva York|El Gran Combo de Puerto Rico|D3|G4|2|G minor
Me Liberé|El Gran Combo de Puerto Rico|D3|G4|2|D minor
Ojalá que Llueva Café|Juan Luis Guerra|C3|F4|1|C major
La Bilirrubina|Juan Luis Guerra|C3|G4|2|C major
El Niágara en Bicicleta|Juan Luis Guerra|C3|G4|2|G major
A Pedir Su Mano|Juan Luis Guerra|C3|G4|2|C major
Las Avispas|Juan Luis Guerra|C3|F4|1|F major
El Venao|Los Cantantes|D3|G4|2|G minor
La Dueña del Swing|Los Hermanos Rosario|C3|G4|2|C minor
Rompecintura|Los Hermanos Rosario|C3|G4|2|C minor
Tu Sonrisa|Elvis Crespo|E3|A4|2|A minor
Píntame|Elvis Crespo|E3|A4|2|E minor
El Africano|Wilfrido Vargas|C3|G4|2|C major
Abusadora|Wilfrido Vargas|C3|G4|2|C minor
Cali Pachanguero|Grupo Niche|D3|G4|2|G minor
Una Aventura|Grupo Niche|D3|G4|2|D minor
Sin Sentimiento|Grupo Niche|D3|G4|2|G minor
Juliana|Grupo Niche|D3|G4|2|G minor
Gotas de Lluvia|Grupo Niche|D3|G4|2|D minor
El Preso|Fruko y sus Tesos|B2|E4|1|E minor
Plástico|Rubén Blades & Willie Colón|D3|A4|2|D minor
Decisiones|Rubén Blades|C3|G4|2|G minor
Periódico de Ayer|Héctor Lavoe|D3|A4|2|A minor
Calle Luna Calle Sol|Héctor Lavoe & Willie Colón|D3|G4|2|G minor
Usted Abusó|Celia Cruz|G3|C5|2|C minor
Ríe y Llora|Celia Cruz|G3|C5|2|C minor
Lluvia|Eddie Santiago|D3|A4|2|D minor
""",
"latinpop": """
Mientes Tan Bien|Sin Bandera|D3|A4|2|A minor
Kilómetros|Sin Bandera|D3|A4|2|D major
Te Vi Venir|Sin Bandera|D3|A4|2|D major
Me Gustas Tú|Manu Chao|C3|G3|1|C major
Clandestino|Manu Chao|B2|E4|1|E minor
Tacones Rojos|Sebastián Yatra|C3|G4|2|C major
Traicionera|Sebastián Yatra|C3|G4|2|G minor
Pareja del Año|Sebastián Yatra & Myke Towers|C3|G4|2|C major
Una Lady Como Tú|Manuel Turizo|B2|E4|1|E minor
Hecha Pa' Mí|Boza|B2|E4|1|E minor
Otra Vez|Zion & Lennox & J Balvin|C3|G4|2|C minor
Si Una Vez|Selena|A3|D5|2|D minor
Tú|Shakira|A3|D5|2|D major
Ciega, Sordomuda|Shakira|A3|D5|2|A minor
Fotografía|Juanes & Nelly Furtado|D3|G4|2|G major
Rabiosa|Shakira|A3|D5|2|A minor
Dime|Beth|G3|C5|2|C major
Me Muero|La 5ª Estación|A3|D5|2|D minor
Algo Más|La 5ª Estación|A3|D5|2|A minor
Lloraré las Penas|David Bisbal|E3|B4|3|E minor
Quién Me Iba a Decir|David Bisbal|D3|A4|2|D minor
Tan Sólo Tú|Franco De Vita & Alejandra Guzmán|C3|G4|2|G major
Te Amo|Franco De Vita|C3|G4|2|C major
Tú de Qué Vas|Franco De Vita|C3|G4|2|G major
Sólo Importas Tú|Franco De Vita|C3|G4|2|C major
Corazón|Maluma ft. Nego do Borel|C3|F4|1|F minor
Vuelve|Daddy Yankee & Bad Bunny|B2|E4|1|E minor
La Gozadera|Gente de Zona & Marc Anthony|D3|A4|2|D minor
Duele el Corazón|Enrique Iglesias ft. Wisin|E3|A4|2|E minor
Súbeme la Radio|Enrique Iglesias|D3|A4|2|D minor
Tal Vez|Ricky Martin|C3|G4|2|C major
Fuego de Noche, Nieve de Día|Ricky Martin|D3|A4|2|D minor
""",
"regional": """
Sombras|Javier Solís|A2|E4|2|A minor
Esclavo y Amo|Javier Solís|A2|E4|2|E minor
Amorcito Corazón|Pedro Infante|B2|E4|1|E major
Cien Años|Pedro Infante|B2|E4|1|E major
Las Mañanitas|Traditional (Pedro Infante)|C3|E4|1|C major
Ella|José Alfredo Jiménez|A2|D4|1|D major
Caminos de Guanajuato|José Alfredo Jiménez|A2|D4|1|D major
Por Tu Maldito Amor|Vicente Fernández|A2|E4|2|E major
Lástima Que Seas Ajena|Vicente Fernández|A2|D4|2|D major
De Qué Manera Te Olvido|Vicente Fernández|A2|E4|2|E major
Acá Entre Nos|Vicente Fernández|A2|D4|2|D major
Estos Celos|Vicente Fernández|A2|E4|2|E major
Hermoso Cariño|Vicente Fernández|A2|D4|1|D major
Para Siempre|Vicente Fernández|A2|E4|2|E major
El Hijo del Pueblo|Alejandro Fernández|B2|F♯4|2|F♯ major
Como Quien Pierde una Estrella|Alejandro Fernández|B2|F♯4|2|B major
Me Dediqué a Perderte|Alejandro Fernández|B2|F♯4|2|B minor
Nube Viajera|Alejandro Fernández|B2|E4|2|E major
Te Hubieras Ido Antes|Julión Álvarez|A2|D4|1|D major
Mi Razón de Ser|Banda MS|B2|E4|1|E major
Hermosa Experiencia|Banda MS|B2|E4|1|E major
El Color de Tus Ojos|Banda MS|C3|F4|1|F major
Háblame de Ti|Banda MS|B2|E4|1|E major
Tu Falta de Querer|Mon Laferte|A3|D5|2|D minor
Corrido de Juanito|Calibre 50|A2|D4|1|D minor
Ya Supérame|Grupo Firme|A2|D4|1|D major
El Tóxico|Grupo Firme & Carin León|A2|D4|1|D major
Primera Cita|Carin León|A2|D4|1|D major
Según Quién|Maluma & Carin León|A2|E4|2|E major
Que Vuelvas|Carin León & Grupo Frontera|A2|D4|1|D major
Un x100to|Grupo Frontera & Bad Bunny|A2|D4|1|D major
No Se Va|Grupo Frontera|A2|D4|1|A major
Tulum|Peso Pluma & Grupo Frontera|A2|D4|1|D minor
PRC|Peso Pluma & Natanael Cano|A2|D4|1|D minor
AMG|Natanael Cano, Peso Pluma & Gabito Ballesteros|A2|D4|1|A minor
Chale|Edén Muñoz|A2|E4|2|E major
Te Metiste|Ariel Camacho|A2|D4|1|D major
El Karma|Ariel Camacho|A2|D4|1|D minor
La Chona|Los Tucanes de Tijuana|A2|D4|1|D major
Contrabando y Traición|Los Tigres del Norte|A2|D4|1|D major
La Puerta Negra|Los Tigres del Norte|A2|D4|1|D major
Jefe de Jefes|Los Tigres del Norte|A2|D4|1|D minor
El Sinaloense|Banda El Recodo|B2|E4|1|E major
Mi Gusto Es|Antonio Aguilar|A2|D4|1|D major
""",
"bolero": """
Contigo en la Distancia|Luis Miguel|C3|F4|2|C major
La Barca|Luis Miguel|C3|F4|1|F major
No Me Platiques Más|Luis Miguel|C3|F4|1|C major
Inolvidable|Luis Miguel|C3|F4|1|F major
Usted|Luis Miguel|C3|E4|1|C major
Reloj|Luis Miguel|C3|F4|1|C minor
Solamente una Vez|Luis Miguel|C3|F4|1|F major
El Reloj|Lucho Gatica|C3|E4|1|C minor
Toda una Vida|Los Panchos|C3|E4|1|C major
Contigo|Los Panchos|C3|E4|1|C major
Piel Canela|Bobby Capó|C3|F4|1|F major
Veinte Años|Buena Vista Social Club (Omara Portuondo)|G3|C5|2|C minor
Lágrimas Negras|Bebo Valdés & Diego El Cigala|A2|D4|1|D minor
Nosotros|Pedro Junco (Los Panchos)|C3|E4|1|C major
Cómo Fue|Benny Moré|C3|F4|1|F major
Amor de Mis Amores|Agustín Lara|B2|E4|1|E major
Granada|Agustín Lara|C3|A4|3|F major
Te Doy una Canción|Silvio Rodríguez|C3|E4|1|C major
Unicornio|Silvio Rodríguez|C3|E4|1|C major
Yolanda|Pablo Milanés|C3|F4|1|F major
El Breve Espacio en que No Estás|Pablo Milanés|C3|F4|1|C major
Alfonsina y el Mar|Mercedes Sosa|E3|A4|2|A minor
Todo Cambia|Mercedes Sosa|E3|A4|2|E minor
La Maza|Silvio Rodríguez & Mercedes Sosa|C3|F4|1|C major
Volver a los 17|Violeta Parra|G3|C5|2|C major
Te Recuerdo Amanda|Víctor Jara|C3|F4|1|F major
Somos|Mario Clavell|C3|F4|1|F major
""",
"rockesp": """
Te Lloré un Río|Maná|E3|A4|2|A major
Me Vale|Maná|E3|A4|2|E major
Cuando los Ángeles Lloran|Maná|E3|A4|2|A minor
Coqueta|Soda Stereo|B2|E4|1|E minor
Cuando Pase el Temblor|Soda Stereo|B2|E4|1|E minor
Té para Tres|Soda Stereo|B2|E4|1|E minor
En la Ciudad de la Furia|Soda Stereo|B2|F♯4|2|B minor
Crimen|Gustavo Cerati|B2|E4|1|E minor
Puente|Gustavo Cerati|B2|F♯4|2|B major
La Muralla Verde|Los Enanitos Verdes|E3|A4|2|A major
Luz de Día|Los Enanitos Verdes|E3|A4|2|E major
Mátenme Porque Me Muero|Caifanes|C3|G4|2|G minor
La Negra Tomasa|Caifanes|C3|G4|2|C major
Afuera|Caifanes|C3|G4|2|C minor
Viento|Caifanes|C3|G4|2|G minor
Labios Rotos|Zoé|C3|F4|1|F minor
Soñé|Zoé|C3|F4|1|C minor
Locos|León Larregui|C3|F4|1|F major
Las Flores|Café Tacvba|C3|G4|2|G major
Matador|Los Fabulosos Cadillacs|A2|D4|1|D minor
Vasos Vacíos|Los Fabulosos Cadillacs & Celia Cruz|A2|D4|1|A minor
Mal Bicho|Los Fabulosos Cadillacs|A2|D4|1|D minor
Lobo-hombre en París|La Unión|B2|E4|1|E minor
Maldito Duende|Héroes del Silencio|C3|G4|2|C minor
Entre Dos Tierras|Héroes del Silencio|C3|G4|2|G minor
La Chica de Ayer|Nacha Pop|B2|E4|1|E minor
Cuéntame al Oído|La Oreja de Van Gogh|A3|D5|2|D minor
Corazón Delator|Soda Stereo|B2|E4|1|E minor
Florecita Rockera|Aterciopelados|G3|C5|2|C minor
Rock and Roll en la Plaza del Pueblo|Tequila|C3|G4|2|C major
Me Voy|Julieta Venegas|A3|D5|2|D major
Andar Conmigo|Julieta Venegas|A3|D5|2|A major
Limón y Sal|Julieta Venegas|A3|D5|2|D major
""",
}


def slug(s):
    s = unicodedata.normalize("NFKD", s).encode("ascii", "ignore").decode().lower()
    return re.sub(r"[^a-z0-9]+", "-", s).strip("-")


def main():
    d = json.load(open(PATH))
    if any(g["id"] == "reggaeton" for g in d["genres"]):
        print("already split"); return
    # Genres: Latin stays as the parent chip, sections follow it.
    out_genres = []
    for g in d["genres"]:
        if g["id"] == "latin":
            out_genres.append(g)
            out_genres += [{"id": i, "name": n, "emoji": e, "parent": "latin"} for i, n, e in SUBS]
        else:
            out_genres.append(g)
    d["genres"] = out_genres

    keys = {sub: v.split() for sub, v in EXISTING.items()}
    for s in d["songs"]:
        if s["genre"] != "latin":
            continue
        s["genre"] = next((sub for sub, ks in keys.items() if any(s["id"].startswith(k) for k in ks)), "latinpop")

    have = {(slug(s["title"]), slug(s["artist"].split(" ft")[0].split(" &")[0])) for s in d["songs"]}
    ids = {s["id"] for s in d["songs"]}
    added = 0
    for sub, block in NEW.items():
        for line in block.strip().splitlines():
            title, artist, low, high, diff, key = [x.strip() for x in line.split("|")]
            k = (slug(title), slug(artist.split(" ft")[0].split(" &")[0]))
            if k in have:
                continue
            have.add(k)
            sid = slug(title + " " + artist)[:80]
            while sid in ids:
                sid += "-2"
            ids.add(sid)
            d["songs"].append({"id": sid, "title": title, "artist": artist, "genre": sub, "key": key,
                               "low": low, "high": high, "difficulty": int(diff), "verified": False,
                               "source": SOURCE})
            added += 1
    json.dump(d, open(PATH, "w"), ensure_ascii=False, indent=1)
    print("added", added)


if __name__ == "__main__":
    main()
