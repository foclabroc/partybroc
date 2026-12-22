// Duel fatal : questions pour les enfants, écrites à la main, à répondre À VOIX HAUTE (une seule réponse courte).
// Une ligne = catégorie | question | réponse. Rien qui trahisse le secret du Père Noël.
const parse = (level, text) => text.trim().split('\n').map((l) => {
  const [category, question, good] = l.split('|').map((x) => x.trim());
  return { id: null, level, category, question, good };
});

export const KIDS_7_10 = parse(1, `
Nature & animaux|Quel animal fait « miaou » ?|Le chat
Nature & animaux|Comment s’appelle le bébé de la vache ?|Le veau
Nature & animaux|Comment s’appelle le bébé du cheval ?|Le poulain
Nature & animaux|Comment s’appelle le bébé de la poule ?|Le poussin
Nature & animaux|Comment s’appelle la femelle du mouton ?|La brebis
Nature & animaux|Quel animal fabrique le miel ?|L’abeille
Nature & animaux|Combien de pattes a une araignée ?|8
Nature & animaux|Combien de pattes a une fourmi ?|6
Nature & animaux|Quel animal a une trompe ?|L’éléphant
Nature & animaux|Quel animal a un très long cou ?|La girafe
Nature & animaux|Quel animal noir et blanc mange du bambou ?|Le panda
Nature & animaux|Quel animal porte sa maison sur son dos et laisse de la bave ?|L’escargot
Nature & animaux|Quel animal est surnommé le roi des animaux ?|Le lion
Nature & animaux|Quel animal a des rayures noires et blanches et ressemble à un cheval ?|Le zèbre
Nature & animaux|En quel insecte se transforme la chenille ?|Le papillon
Nature & animaux|Quel animal australien a une poche sur le ventre et fait des bonds ?|Le kangourou
Nature & animaux|Quel fruit donne le chêne ?|Le gland
Nature & animaux|De quelle couleur est une coccinelle, avec ses points noirs ?|Rouge
Nature & animaux|Quel animal se roule en boule et a des piquants ?|Le hérisson
Nature & animaux|Que devient un têtard en grandissant ?|Une grenouille
Nature & animaux|Quel est le plus grand animal du monde ?|La baleine bleue
Nature & animaux|En quelle saison les feuilles des arbres tombent-elles ?|En automne
Nature & animaux|Comment s’appelle la maison des abeilles ?|La ruche
Nature & animaux|Quel oiseau noir et blanc ne vole pas mais nage très bien ?|Le manchot (pingouin accepté)
Nature & animaux|Comment s’appelle le mâle de la poule ?|Le coq
Sciences|Combien font 7 plus 8 ?|15
Sciences|Combien font 5 fois 6 ?|30
Sciences|Combien font 20 moins 7 ?|13
Sciences|Quelle est la moitié de 50 ?|25
Sciences|Quel est le double de 12 ?|24
Sciences|Combien font 9 fois 3 ?|27
Sciences|Combien de côtés a un triangle ?|3
Sciences|Quelle forme a quatre côtés égaux et quatre angles droits ?|Le carré
Sciences|Combien y a-t-il de minutes dans une heure ?|60
Sciences|Combien y a-t-il d’heures dans une journée ?|24
Sciences|Combien de jours y a-t-il dans une semaine ?|7
Sciences|Combien de mois y a-t-il dans une année ?|12
Sciences|Quel mois vient juste après mars ?|Avril
Sciences|Quel jour vient juste avant dimanche ?|Samedi
Sciences|Autour de quelle étoile tourne la Terre ?|Le Soleil
Sciences|Que devient l’eau quand elle gèle ?|De la glace
Sciences|Quelle couleur obtient-on en mélangeant du bleu et du jaune ?|Vert
Sciences|Quelle couleur obtient-on en mélangeant du rouge et du jaune ?|Orange
Sciences|Quelle couleur obtient-on en mélangeant du rouge et du blanc ?|Rose
Sciences|Combien de doigts a-t-on en tout sur les deux mains ?|10
Sciences|Avec quelle partie du corps sent-on les odeurs ?|Le nez
Sciences|Quel organe bat dans la poitrine ?|Le cœur
Sciences|Qu’est-ce qui tourne autour de la Terre et brille la nuit ?|La Lune
Sciences|Quel instrument sert à mesurer la température ?|Le thermomètre
Sciences|Combien y a-t-il de centimètres dans un mètre ?|100
Géographie|Quelle est la capitale de la France ?|Paris
Géographie|De quelles couleurs est le drapeau français ?|Bleu, blanc, rouge
Géographie|Dans quelle ville se trouve la tour Eiffel ?|Paris
Géographie|Quelle langue parle-t-on en Espagne ?|L’espagnol
Géographie|Quel pays a la forme d’une botte ?|L’Italie
Géographie|Sur quelle planète vivons-nous ?|La Terre
Géographie|Comment appelle-t-on une terre entourée d’eau ?|Une île
Géographie|Quelle est la plus haute montagne de France ?|Le mont Blanc
Géographie|Dans quel pays se trouvent les grandes pyramides et le Sphinx ?|L’Égypte
Géographie|Quel instrument indique le nord ?|La boussole
Géographie|Quelle langue parle-t-on en Angleterre ?|L’anglais
Géographie|Comment appelle-t-on un endroit très sec, plein de sable ?|Un désert
Histoire|Où vivaient les rois au Moyen Âge, avec des tours et un pont-levis ?|Dans un château fort
Histoire|Quels animaux géants ont disparu il y a 66 millions d’années ?|Les dinosaures
Histoire|Comment s’appelait le peuple d’Astérix et Obélix ?|Les Gaulois
Histoire|Que portait un chevalier pour se protéger le corps ?|Une armure
Histoire|Comment appelait-on les rois de l’Égypte ancienne ?|Les pharaons
Histoire|Quel jour est la fête nationale française ?|Le 14 juillet
Cuisine|Avec quoi fait-on les frites ?|Des pommes de terre
Cuisine|Quel fruit jaune et long les singes adorent-ils ?|La banane
Cuisine|Avec quel ingrédient principal fait-on le pain ?|La farine
Cuisine|Que mange-t-on à la Chandeleur ?|Des crêpes
Cuisine|Quel légume orange les lapins aiment-ils grignoter ?|La carotte
Cuisine|Quel gâteau mange-t-on en janvier avec une fève dedans ?|La galette des rois
Cuisine|Avec quel liquide blanc fait-on le fromage ?|Le lait
Cuisine|Quel fruit rouge pousse sur le cerisier ?|La cerise
Cuisine|Quel fruit pousse sur le pommier ?|La pomme
Cinéma & séries|Quel est le métier de Mario dans les jeux vidéo ?|Plombier
Cinéma & séries|Comment s’appelle le bonhomme de neige de « La Reine des neiges » ?|Olaf
Cinéma & séries|De quelle couleur est Pikachu ?|Jaune
Cinéma & séries|Comment s’appelle le cow-boy de « Toy Story » ?|Woody
Cinéma & séries|Comment s’appelle le petit poisson-clown que son papa cherche dans tout l’océan ?|Nemo
Cinéma & séries|Quel super-héros grimpe aux murs et lance des toiles ?|Spider-Man
Cinéma & séries|Comment s’appelle le petit chien blanc de Tintin ?|Milou
Cinéma & séries|Quel héros est tombé dans la potion magique quand il était petit ?|Obélix
Cinéma & séries|Quelle princesse perd sa chaussure au bal ?|Cendrillon
Cinéma & séries|Combien de nains vivent avec Blanche-Neige ?|7
Cinéma & séries|Quel personnage en bois voit son nez s’allonger quand il ment ?|Pinocchio
Cinéma & séries|Dans l’histoire, qui porte une galette et un petit pot de beurre à sa grand-mère ?|Le Petit Chaperon rouge
Cinéma & séries|Quelle éponge jaune habite dans un ananas sous la mer ?|Bob l’éponge
Cinéma & séries|Comment s’appelle le frère de Mario, habillé en vert ?|Luigi
Cinéma & séries|Comment s’appelle le petit lion du film « Le Roi lion » ?|Simba
Cinéma & séries|Combien y a-t-il de petits cochons dans l’histoire du grand méchant loup ?|3
Sport|Avec quoi tape-t-on dans la balle au tennis ?|Une raquette
Sport|Combien y a-t-il de joueurs dans une équipe de football sur le terrain ?|11
Sport|Quel sport se pratique dans une piscine ?|La natation
Sport|De quelle couleur est le carton qui exclut un joueur au football ?|Rouge
Sport|Dans quel sport marque-t-on des paniers ?|Le basket
Sport|Quel sport pratique-t-on sur un tatami avec un kimono et des ceintures ?|Le judo
Sport|Sur quoi glisse-t-on pour descendre une piste enneigée ?|Des skis
Sport|Quel joueur de foot a le droit de toucher le ballon avec les mains dans sa surface ?|Le gardien de but
Sport|Combien de roues a un vélo ?|2
Musique|Sur quel instrument appuie-t-on sur des touches noires et blanches ?|Le piano
Musique|Quel instrument frappe-t-on avec des baguettes ?|La batterie (ou le tambour)
Musique|Quelle note vient juste après do ?|Ré
Musique|Combien y a-t-il de notes dans la gamme : do, ré, mi… ?|7
Musique|Dans la chanson, sur quel pont y danse-t-on tous en rond ?|Le pont d’Avignon
Culture G|Quel est le contraire de « grand » ?|Petit
Culture G|Quel est le contraire de « lourd » ?|Léger
Culture G|Quel est le pluriel de « cheval » ?|Chevaux
Culture G|Combien y a-t-il de lettres dans l’alphabet ?|26
Culture G|Quelle est la première lettre de l’alphabet ?|A
Culture G|Quelle est la dernière lettre de l’alphabet ?|Z
Culture G|Comment dit-on « chien » en anglais ?|Dog
Culture G|Comment dit-on « rouge » en anglais ?|Red
Culture G|Comment dit-on « merci » en anglais ?|Thank you
Culture G|De quelle couleur est le feu quand les voitures doivent s’arrêter ?|Rouge
Culture G|Qui éteint les incendies ?|Les pompiers
Culture G|Chez qui va-t-on quand on a mal aux dents ?|Le dentiste
Culture G|Comment appelle-t-on la personne qui conduit un avion ?|Le pilote
Culture G|Comment s’appellent les enfants de ton oncle et de ta tante ?|Les cousins
Culture G|Quel jour du mois de décembre fête-t-on Noël ?|Le 25
Culture G|Quel arbre décore-t-on à Noël ?|Le sapin
Culture G|Quels animaux tirent le traîneau du Père Noël ?|Les rennes
Culture G|Quel jour fait-on des blagues avec un poisson en papier ?|Le 1er avril
Culture G|À quelle fête se déguise-t-on en sorcière le 31 octobre ?|Halloween
`);

export const KIDS_11_16 = parse(2, `
Géographie|Quelle est la capitale de l’Espagne ?|Madrid
Géographie|Quelle est la capitale de l’Italie ?|Rome
Géographie|Quelle est la capitale de l’Allemagne ?|Berlin
Géographie|Quelle est la capitale du Royaume-Uni ?|Londres
Géographie|Quelle est la capitale du Portugal ?|Lisbonne
Géographie|Quelle est la capitale du Japon ?|Tokyo
Géographie|Quelle est la capitale de la Belgique ?|Bruxelles
Géographie|Quelle est la capitale des États-Unis ?|Washington
Géographie|Quel est le plus grand océan du monde ?|Le Pacifique
Géographie|Sur quel continent se trouve l’Égypte ?|L’Afrique
Géographie|Quel fleuve traverse Paris ?|La Seine
Géographie|Quelle est la plus haute montagne du monde ?|L’Everest
Géographie|Quel est le plus grand pays du monde ?|La Russie
Géographie|Quelle chaîne de montagnes sépare la France de l’Espagne ?|Les Pyrénées
Géographie|Quelle mer borde Marseille et Nice ?|La Méditerranée
Géographie|Quelle île française est surnommée l’île de Beauté ?|La Corse
Géographie|Quel pays a une feuille d’érable sur son drapeau ?|Le Canada
Géographie|Dans quelle ville se trouve la statue de la Liberté ?|New York
Géographie|Dans quel pays se trouve la Grande Muraille ?|La Chine
Géographie|Quel est le plus grand désert chaud du monde ?|Le Sahara
Géographie|Quelle ville italienne est célèbre pour ses canaux et ses gondoles ?|Venise
Géographie|Quel continent est recouvert de glace, autour du pôle Sud ?|L’Antarctique
Géographie|Comment s’appelle la ligne imaginaire qui coupe la Terre en deux hémisphères nord et sud ?|L’équateur
Géographie|Quelle monnaie utilise-t-on en France ?|L’euro
Histoire|En quelle année a eu lieu la prise de la Bastille ?|1789
Histoire|Quel roi était surnommé le Roi-Soleil ?|Louis XIV
Histoire|Quel château Louis XIV a-t-il fait agrandir près de Paris ?|Versailles
Histoire|Quel chef gaulois a été vaincu à Alésia ?|Vercingétorix
Histoire|Quel général romain a vaincu les Gaulois à Alésia ?|Jules César
Histoire|En quelle année a commencé la Première Guerre mondiale ?|1914
Histoire|En quelle année s’est terminée la Seconde Guerre mondiale ?|1945
Histoire|Quel empereur français a perdu la bataille de Waterloo ?|Napoléon
Histoire|Quelle jeune femme a délivré Orléans pendant la guerre de Cent Ans ?|Jeanne d’Arc
Histoire|Qui a été le premier homme à marcher sur la Lune ?|Neil Armstrong
Histoire|Quel empereur a été couronné en l’an 800 ?|Charlemagne
Histoire|Quelle ville antique a été ensevelie par le Vésuve en l’an 79 ?|Pompéi
Histoire|Comment s’appelle l’écriture des anciens Égyptiens ?|Les hiéroglyphes
Histoire|Dans quel grand monument de Rome se battaient les gladiateurs ?|Le Colisée
Histoire|Quel peuple du Nord naviguait sur des drakkars ?|Les Vikings
Histoire|Quel explorateur est arrivé en Amérique en 1492 ?|Christophe Colomb
Histoire|Quel mur a été ouvert en 1989 en Allemagne ?|Le mur de Berlin
Histoire|Quel ministre a rendu l’école gratuite et obligatoire au XIXe siècle ?|Jules Ferry
Sciences|Combien font 7 fois 8 ?|56
Sciences|Combien font 9 fois 6 ?|54
Sciences|Combien font 12 fois 12 ?|144
Sciences|Combien font 25 % de 200 ?|50
Sciences|Combien font 1 000 moins 350 ?|650
Sciences|Quelle est la racine carrée de 81 ?|9
Sciences|Combien de degrés mesure un angle droit ?|90
Sciences|Combien de côtés a un hexagone ?|6
Sciences|Quel nombre, égal à environ 3,14, sert à calculer le périmètre d’un cercle ?|Pi
Sciences|Quelle est la formule chimique de l’eau ?|H2O
Sciences|Quel gaz respirons-nous pour vivre ?|L’oxygène
Sciences|Quelle planète est la plus proche du Soleil ?|Mercure
Sciences|Quelle est la plus grande planète du système solaire ?|Jupiter
Sciences|Quelle planète est célèbre pour ses grands anneaux ?|Saturne
Sciences|Quelle force nous attire vers le sol ?|La gravité
Sciences|Combien y a-t-il de secondes dans une minute ?|60
Sciences|Combien y a-t-il de mètres dans un kilomètre ?|1 000
Sciences|Quel organe filtre le sang et fabrique l’urine ?|Les reins
Sciences|Quel organe nous sert à respirer ?|Les poumons
Sciences|Comment s’appelle l’ensemble des os du corps ?|Le squelette
Sciences|Quel est l’os le plus long du corps humain ?|Le fémur
Sciences|Combien de dents a un adulte, dents de sagesse comprises ?|32
Sciences|Quel savant a développé la théorie de la relativité ?|Albert Einstein
Sciences|Quelle savante a reçu deux prix Nobel pour ses travaux sur la radioactivité ?|Marie Curie
Sciences|Comment appelle-t-on un scientifique qui étudie les étoiles ?|Un astronome
Sciences|Quel métal un aimant attire-t-il ?|Le fer
Sciences|À quelle température l’eau gèle-t-elle ?|0 °C
Nature & animaux|Quel est l’animal terrestre le plus rapide ?|Le guépard
Nature & animaux|Quel est le plus grand oiseau du monde ?|L’autruche
Nature & animaux|Comment appelle-t-on un animal qui ne mange que des plantes ?|Un herbivore
Nature & animaux|Comment appelle-t-on un animal qui mange de tout ?|Un omnivore
Nature & animaux|Grâce à quel phénomène les plantes utilisent-elles la lumière pour se nourrir ?|La photosynthèse
Nature & animaux|Quel reptile change de couleur ?|Le caméléon
Nature & animaux|Combien de bras a une pieuvre ?|8
Nature & animaux|Comment s’appelle la femelle du sanglier ?|La laie
Nature & animaux|Comment s’appelle le petit du sanglier ?|Le marcassin
Nature & animaux|Quel mammifère construit des barrages sur les rivières ?|Le castor
Nature & animaux|Comment s’appelle le cri du cheval ?|Le hennissement
Nature & animaux|Le dauphin est-il un poisson ou un mammifère ?|Un mammifère
Cuisine|De quel pays vient la pizza ?|L’Italie
Cuisine|De quel pays viennent les sushis ?|Le Japon
Cuisine|Avec quel fruit fait-on le guacamole ?|L’avocat
Cuisine|Avec quel fruit fait-on le vin ?|Le raisin
Cuisine|Avec quelle graine fabrique-t-on le chocolat ?|Le cacao
Cuisine|Quelle ville a donné son nom à une célèbre moutarde ?|Dijon
Sport|Tous les combien d’années ont lieu les Jeux olympiques d’été ?|4 ans
Sport|Combien d’anneaux y a-t-il sur le drapeau olympique ?|5
Sport|Quelle ville a accueilli les Jeux olympiques d’été en 2024 ?|Paris
Sport|Quel pays a gagné la Coupe du monde de football en 2018 ?|La France
Sport|Combien de points vaut un panier marqué de loin au basket ?|3
Sport|Combien y a-t-il de joueurs dans une équipe de rugby à XV ?|15
Sport|Combien de temps dure un match de football, sans les prolongations ?|90 minutes
Sport|Quel maillot porte le premier du Tour de France ?|Le maillot jaune
Sport|Quelle distance fait un marathon, à un kilomètre près ?|42 km
Sport|Quel joueur français porte le prénom Kylian ?|Mbappé
Cinéma & séries|Comment s’appelle l’école de sorciers de Harry Potter ?|Poudlard
Cinéma & séries|Comment s’appelle la chouette de Harry Potter ?|Hedwige
Cinéma & séries|De quelle couleur est le sabre laser de Dark Vador ?|Rouge
Cinéma & séries|Quel super-héros vient de la planète Krypton ?|Superman
Cinéma & séries|Quel super-héros porte un marteau appelé Mjöllnir ?|Thor
Cinéma & séries|Comment s’appelle le héros de « One Piece » au chapeau de paille ?|Luffy
Cinéma & séries|Dans « Dragon Ball », combien de boules de cristal faut-il réunir ?|7
Cinéma & séries|Comment s’appelle le majordome de Batman ?|Alfred
Cinéma & séries|Quel jeu vidéo est fait de cubes, avec des creepers ?|Minecraft
Cinéma & séries|Quel hérisson bleu court très vite dans les jeux vidéo ?|Sonic
Cinéma & séries|Comment s’appelle le héros des jeux « The Legend of Zelda » ?|Link
Cinéma & séries|Quel ogre vert vit dans un marais avec un âne bavard ?|Shrek
Cinéma & séries|Comment s’appelle le méchant oncle de Simba dans « Le Roi lion » ?|Scar
Musique|Combien de cordes a un violon ?|4
Musique|Comment s’appelle l’hymne national français ?|La Marseillaise
Musique|Quel compositeur a écrit « La Flûte enchantée » ?|Mozart
Musique|De quel pays viennent les Beatles ?|L’Angleterre
Musique|Comment appelle-t-on la personne qui dirige un orchestre ?|Le chef d’orchestre
Culture G|Qui a peint « La Joconde » ?|Léonard de Vinci
Culture G|Dans quel musée parisien peut-on voir « La Joconde » ?|Le Louvre
Culture G|Qui a écrit « Les Misérables » ?|Victor Hugo
Culture G|Qui a écrit les fables « Le Corbeau et le Renard » et « La Cigale et la Fourmi » ?|Jean de La Fontaine
Culture G|Qui a écrit « Le Petit Prince » ?|Antoine de Saint-Exupéry
Culture G|Qui a écrit « Vingt Mille Lieues sous les mers » ?|Jules Verne
Culture G|Dans la mythologie grecque, qui est le roi des dieux ?|Zeus
Culture G|Dans la mythologie grecque, qui est le dieu de la mer ?|Poséidon
Culture G|Quel monstre au corps d’homme et à la tête de taureau vivait dans le labyrinthe ?|Le Minotaure
Culture G|Comment dit-on « bonjour » en espagnol ?|Hola
Culture G|Comment dit-on « merci » en allemand ?|Danke
Culture G|Quel est le participe passé du verbe « prendre » ?|Pris
Culture G|Combien y a-t-il de cartes dans un jeu complet, sans les jokers ?|52
Culture G|À quel âge a-t-on le droit de voter en France ?|18 ans
Culture G|Comment s’appelle le palais où travaille le président de la République ?|L’Élysée
Technologie|Que signifie le « www » au début d’une adresse Internet ?|World Wide Web
Technologie|Quelle marque a une pomme croquée pour logo ?|Apple
Technologie|Quels sont les deux seuls chiffres utilisés en binaire ?|0 et 1
Technologie|Sur un clavier français, quelles sont les six premières lettres en haut à gauche ?|AZERTY
Technologie|Comment s’appelle le petit accessoire qui déplace le curseur de l’ordinateur ?|La souris
`);
