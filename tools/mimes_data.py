# Mots du « Mime express » (PartyBroc). Tout public, faits pour être mimés.
# Format : "mot affiché|autre réponse acceptée|…" ; difficulté 1 = facile, 2 = difficile.
# Le serveur ignore déjà les accents, les petits mots (le, la, du, se, faire…) et le pluriel :
# « faire du ski » est trouvé avec « ski », « se brosser les dents » avec « brosser dents ».
# Fabriquer le SQL : python tools/mimes_sql.py  → sql/17_mimes.sql

MIMES = {
    'Actions': {
        1: [
            'se brosser les dents|brosse à dents', 'dormir|sommeil|faire dodo', 'manger|repas', 'boire',
            'se laver les mains', 'prendre une douche|douche', 'se coiffer|coiffer|peigner', 'lire|livre|lecture',
            'écrire|stylo', 'téléphoner|téléphone|appeler', 'pleurer', 'rire|rigoler', 'éternuer', 'bâiller',
            'applaudir', 'conduire|voiture', 'pêcher|pêche|canne à pêche', 'faire la vaisselle|vaisselle',
            'balayer|balai', 'repasser|fer à repasser', 'cuisiner|cuisine', 'faire un gâteau|gâteau|pâtisserie',
            'se maquiller|maquillage', 'se raser|rasoir', 'nager|natation|piscine', 'courir|course',
            'sauter|saut', 'danser|danse', 'chanter|chanson', 'jardiner|jardinage', 'tricoter|tricot',
            'peindre|peinture', 'prendre une photo|photo|photographier', 'jouer aux cartes|cartes',
            'faire du vélo|vélo|bicyclette', 'ouvrir une porte|porte', 'taper au clavier|ordinateur|clavier',
            'se moucher|mouchoir', 'souffler les bougies|bougies|anniversaire', 'faire un câlin|câlin',
            'tomber', 'avoir froid|froid', 'avoir chaud|chaud', 'se réveiller|réveil',
        ],
        2: [
            'enfiler un collant|collant', 'changer une couche|couche', 'tondre la pelouse|tondeuse',
            'monter une tente|tente|camping', 'faire ses lacets|lacets', 'mettre des lentilles|lentilles',
            'gonfler un ballon|ballon de baudruche', 'déboucher une bouteille|tire bouchon',
            'éplucher des oignons|oignon|éplucher', 'emballer un cadeau|cadeau', 'faire un selfie|selfie',
            'marcher sur un lego|lego', 'chercher ses clés|clés', 'rater le bus|bus', 'faire une crêpe|crêpe',
            'promener le chien|promenade', 'jongler|jonglage', 'faire un château de sable|château de sable',
            'scier une planche|scie', 'planter un clou|marteau|clou', 'traire une vache|traire',
            'pétrir la pâte|pétrir|boulanger', 'se faire piquer par une guêpe|piqûre|guêpe',
            'monter un meuble en kit|meuble en kit', 'faire du karaoké|karaoké', 'faire la sieste|sieste',
            'chasser une mouche|mouche', 'faire ses courses|courses|caddie', 'décorer le sapin|sapin de noël',
            'faire de la luge|luge', 'faire un bonhomme de neige|bonhomme de neige',
        ],
    },
    'Sports': {
        1: [
            'football|foot', 'tennis', 'ski', 'boxe', 'basket|basketball', 'golf', 'natation',
            'judo', 'patin à glace|patinage', 'équitation|cheval', 'escalade|grimper', 'bowling',
            'ping pong|tennis de table', 'rugby', 'yoga',
        ],
        2: [
            'surf', 'escrime', 'tir à l arc', 'aviron|ramer', 'haltérophilie|haltères|musculation',
            'saut à la perche|perche', 'lancer de javelot|javelot', 'plongeon', 'pétanque|boules',
            'curling', 'parachute|parachutisme', 'skateboard|skate', 'water polo', 'saut en longueur',
            'gymnastique|gym', 'billard', 'kayak|canoë', 'trampoline', 'tir à la corde', 'fléchettes',
        ],
    },
    'Animaux': {
        1: [
            'chat', 'chien', 'lapin', 'singe', 'éléphant', 'poule', 'vache', 'cochon', 'canard',
            'serpent', 'oiseau', 'poisson', 'grenouille', 'lion', 'cheval', 'mouton', 'kangourou',
            'crabe', 'papillon', 'souris',
        ],
        2: [
            'pingouin|manchot', 'girafe', 'crocodile', 'escargot', 'pieuvre|poulpe', 'chauve souris',
            'paon', 'flamant rose', 'gorille', 'hérisson', 'dinosaure', 'araignée', 'abeille', 'requin',
            'tortue', 'phoque', 'hibou|chouette', 'ours', 'coq', 'dauphin', 'moustique', 'chameau|dromadaire',
        ],
    },
    'Métiers': {
        1: [
            'pompier', 'docteur|médecin', 'coiffeur|coiffeuse', 'cuisinier|chef', 'policier|gendarme',
            'professeur|maître|maîtresse|instituteur', 'boulanger', 'dentiste', 'chauffeur de bus',
            'facteur|factrice', 'musicien', 'pilote', 'jardinier', 'peintre', 'serveur|serveuse',
        ],
        2: [
            'astronaute|cosmonaute', 'magicien', 'chirurgien', 'clown', 'plombier', 'chef d orchestre',
            'photographe', 'arbitre', 'vétérinaire', 'boucher', 'mécanicien|garagiste', 'pêcheur',
            'maçon', 'caissier|caissière', 'électricien', 'détective', 'dompteur', 'conducteur de train',
            'agriculteur|fermier', 'déménageur',
        ],
    },
    'Objets': {
        1: [
            'parapluie', 'téléphone', 'guitare', 'ciseaux', 'aspirateur', 'brosse à cheveux',
            'appareil photo', 'clé|clef', 'lunettes', 'chapeau', 'livre', 'marteau', 'trompette',
            'piano', 'balançoire', 'micro|microphone',
        ],
        2: [
            'machine à laver', 'tire bouchon', 'boussole', 'jumelles', 'yo yo', 'sèche cheveux',
            'mixeur', 'télescope|longue vue', 'arrosoir', 'boule de bowling', 'baguette magique',
            'trottinette', 'violon', 'batterie', 'harmonica', 'grille pain', 'perceuse', 'brouette',
            'cerf volant', 'hamac', 'escalator|escalier roulant',
        ],
    },
    'Films et personnages': {
        1: [
            'superman', 'spiderman', 'père noël', 'sorcière', 'fantôme', 'zombie', 'robot', 'pirate',
            'princesse', 'chevalier', 'cowboy', 'vampire', 'roi', 'ninja', 'momie',
        ],
        2: [
            'harry potter', 'king kong', 'tarzan', 'astérix', 'pinocchio', 'titanic', 'le roi lion',
            'dracula', 'cendrillon', 'peter pan', 'shrek', 'blanche neige', 'star wars', 'jurassic park',
            'mary poppins', 'la reine des neiges', 'batman', 'le petit chaperon rouge', 'les dents de la mer',
            'charlie chaplin',
        ],
    },
    'Émotions et situations': {
        1: [
            'avoir peur|peur', 'être en colère|colère', 'être amoureux|amoureux|amour', 'être fatigué|fatigué',
            'être surpris|surprise', 'être triste|tristesse', 'avoir faim|faim', 'avoir mal au ventre|mal au ventre',
        ],
        2: [
            'être timide|timide', 'être jaloux|jalousie', 'avoir le hoquet|hoquet', 'être perdu|perdu',
            'être en retard|retard', 'avoir mal aux dents|mal aux dents', 'avoir des fourmis dans les jambes|fourmis',
            'gagner au loto|loto', 'rater une marche', 'chanter sous la douche', 'un premier rendez vous|rendez vous',
            'un mariage|mariage', 'un anniversaire surprise', 'un embouteillage|bouchon',
        ],
    },
}
