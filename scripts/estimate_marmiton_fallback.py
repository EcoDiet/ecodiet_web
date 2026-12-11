"""Explicitly labelled fallback estimates for free-form Marmiton ingredients.

This module is deliberately separate from the narrower, curated matcher. It
uses the local Ciqual table where a food family is identifiable. Unidentified
foods retain an unknown energy value; they never receive a uniform density.
All masses are for the whole recipe, never for a serving.
"""

import re
import unicodedata
import math
from dataclasses import dataclass

from audit_ai_data import explicit_grams
from suggest_ciqual_matches import ingredient_query, normalize


@dataclass(frozen=True)
class FoodRule:
    pattern: str
    code: str
    unit_g: float
    default_g: float
    kind: str = "solid"
    analogy: str = ""


# Codes are from the project's Ciqual 2025 workbook. A raw food or dry pantry
# ingredient is preferred when the recipe does not specify a prepared product.
# unit_g and default_g are project assumptions, not facts from Ciqual.
RULES = [
    # Reviewed aliases: actual Ciqual foods, no uniform energy fallback.
    FoodRule(r"\bmanchons? de canards?\b", "36203", 100, 400, "bone_duck", "proxy_cuisse_canard_pour_manchon"),
    FoodRule(r"\bboeuf pour bourguignon\b", "6270", 150, 500),
    FoodRule(r"\bcapres?\b", "11040", 1, 15, "sauce"),
    FoodRule(r"\bricotta\b", "19585", 100, 100),
    FoodRule(r"\btoastinettes?\b", "12300", 20, 40),
    FoodRule(r"\b(?:riesling|vin jaune)\b", "5215", 100, 100, "liquid"),
    FoodRule(r"\bsauce nuoc mam\b", "11194", 15, 15, "sauce"),
    FoodRule(r"\bchili en poudre\b", "11088", 1, 1, "spice", "proxy_piment_cayenne_pour_melange_chili"),
    FoodRule(r"\bpaprika\b", "11049", 2, 2, "spice"),
    FoodRule(r"\bcurcuma\b", "11089", 2, 2, "spice"),
    FoodRule(r"\byaourt a la grecque\b", "19860", 125, 125, "liquid"),
    FoodRule(r"\bcepes?\b", "20160", 20, 200, "mushroom"),
    FoodRule(r"\bpesto\b", "11179", 15, 30, "sauce"),
    FoodRule(r"\bfarine (?:tamisee|fluide)\b|\brase de farine\b", "9436", 100, 20, "powder"),
    FoodRule(r"\b(?:brins? de )?thym\b", "11070", 2, 2, "herb"),
    FoodRule(r"\b(?:grosse |petite )?pincee de sel\b", "11017", 5, 5, "salt"),
    FoodRule(r"\b(?:salades? vertes?|laitues?|salade)\b", "20031", 10, 80, "leaf"),
    FoodRule(r"^eau environ$", "18066", 200, 0, "water"),
    FoodRule(r"\bmerlu entier\b", "26044", 1500, 1500, "bone_fish"),
    FoodRule(r"^bar\b", "26072", 1500, 1500, "bone_fish"),
    FoodRule(r"\bcouteaux\b", "10017", 10, 200, analogy="proxy_palourde_pour_couteau_chair"),
    FoodRule(r"\bcardamome\b", "11075", 0.2, 1, "spice", "proxy_cardamome_poudre_pour_capsule"),
    FoodRule(r"\bpoitrine de porc demi sel\b", "28550", 150, 400),
    FoodRule(r"\bpoitrine (?:de porc )?fumee\b", "28502", 25, 100),
    FoodRule(r"\bpoitrine de porc\b", "28002", 150, 400),
    FoodRule(r"\bboeuf cuit\b", "6271", 150, 400),
    FoodRule(r"\bthon cuit\b", "26041", 150, 200),
    FoodRule(r"\bchoucroute cuite\b", "20308", 1000, 500, analogy="proxy_chou_cuit_pour_chou_fermente"),
    FoodRule(r"\bpieds? de porc\b", "28540", 350, 350, "bone_poultry"),
    FoodRule(r"\bgraisse de canard\b", "16550", 15, 15, "fat"),
    FoodRule(r"\bail\b", "11000", 3, 6),
    FoodRule(r"\bgraisse d oie\b", "16560", 15, 15, "fat"),
    FoodRule(r"\bbeurre de (?:cacahuetes?|arachides?)\b|\bpate d arachide\b", "15202", 15, 30, "nut_butter"),
    FoodRule(r"\bfoies? gras\b", "8331", 100, 100),
    FoodRule(r"\bfoies? de (?:volailles?|poulets?)\b", "40108", 100, 100),
    FoodRule(r"\bfoies? de veau\b", "40106", 150, 150),
    FoodRule(r"\bfoies? de porc\b", "40119", 1000, 1000),
    FoodRule(r"\bfoies? de (?:mouton|agneau)\b", "40102", 500, 500),
    FoodRule(r"\bgesiers? de (?:volailles?|poulets?)\b", "40700", 25, 150),
    FoodRule(r"\bpaupiettes? de (?:poulets?|volailles?)\b", "25126", 150, 300),
    FoodRule(r"\bconfits? de canards?\b", "8110", 300, 300, "bone_duck"),
    FoodRule(r"\bblancs? d oeufs?\b", "22001", 33, 33),
    FoodRule(r"\b(?:genievre|genevrier)\b", "11052", 0.2, 1, "spice", "proxy_epice_seche_clou_de_girofle"),
    FoodRule(r"\b(?:feuilles? de )?pates? a dumplings\b", "9815", 10, 100, "dumpling", "proxy_pate_fraiche_pour_dumpling"),
    FoodRule(r"\b(?:pates? a )?lasagnes? fraiches?\b", "9815", 30, 250, "lasagne"),
    FoodRule(r"\b(?:pates? a )?lasagnes?\b", "9810", 17, 200, "lasagne"),
    FoodRule(r"\b(?:tagliatelles?|pates?|nouilles?) (?:larges? |fines? )?fraiches?\b", "9815", 100, 250),
    FoodRule(r"\bsaumon fume\b", "26037", 30, 150),
    FoodRule(r"\bsaumon\b.*\bcuit\b", "26038", 150, 200),
    FoodRule(r"\bcrevettes? cuites?\b", "10007", 12, 150),
    FoodRule(r"\bthon\b.*\b(?:huile|huiles)\b", "26180", 140, 140),
    FoodRule(r"\bthon\b.*\b(?:naturel|boite|conserve)\b", "26039", 140, 140),
    FoodRule(r"\b(?:fromages? a )?raclette\b", "12749", 30, 200),
    FoodRule(r"\blentilles?\b.*\b(?:cuites?|boites?|conserve)\b", "20360", 100, 200),
    FoodRule(r"\bpois chiches?\b.*\b(?:cuits?|boites?|conserve)\b", "20507", 100, 200),
    FoodRule(r"\bharicots? rouges?\b.*\b(?:cuits?|boites?|conserve)\b", "20503", 100, 200),
    FoodRule(r"\bharicots? blancs?\b.*\b(?:cuits?|boites?|conserve)\b", "20502", 100, 200),
    # Specific cuts and breads must precede whole animals and generic bread.
    FoodRule(r"\bcoeurs? de canards?\b", "40054", 25, 250, analogy="proxy_coeur_poulet_pour_coeur_canard"),
    FoodRule(r"\baiguillettes? de canards?\b", "36201", 40, 200),
    FoodRule(r"\bmagrets? de canards?\b", "36206", 380, 380),
    FoodRule(r"\bcuisses? de canards?\b.*\bconfites?\b", "8109", 300, 300, "bone_duck"),
    FoodRule(r"\bcuisses? de canards?\b", "36203", 300, 300, "bone_duck"),
    FoodRule(r"\bcuisses? de pintades?\b", "36703", 180, 180, "bone_poultry"),
    FoodRule(r"\b(?:rables?|cuisses?) de lapins?\b", "34001", 250, 250, "bone_poultry"),
    FoodRule(r"\bailes? de poulets?\b", "36023", 105, 105, "bone_poultry"),
    FoodRule(r"\b(?:cuisses?|pilons?) de poulets?\b", "36024", 250, 250, "bone_poultry"),
    FoodRule(r"\b(?:escalopes?|filets?) de poulets?\b", "36017", 150, 150),
    FoodRule(r"\bpains? (?:pour |a )?(?:hamburgers?|burgers?)\b", "7259", 65, 65),
    FoodRule(r"\bpains? (?:pour |a )?hot dogs?\b", "7259", 60, 60),
    FoodRule(r"\bpains? pitas?\b", "7180", 80, 80),
    FoodRule(r"\bpains? brioches?\b", "7225", 60, 60),
    FoodRule(r"\bsaumons? entiers?\b", "26036", 2000, 2000, "bone_fish"),
    FoodRule(r"\bolives?\b(?! vert| noir)", "13033", 5, 30),
    FoodRule(r"\bjaunes? d oeufs?\b", "22002", 17, 17),
    FoodRule(r"\b(?:laitue|salade verte)\b", "20031", 10, 80, "leaf"),
    FoodRule(r"\b(?:porto|madere)\b", "1006", 750, 100, "wine"),
    FoodRule(r"\broti de boeuf\b", "6270", 800, 800),
    FoodRule(r"\b(?:paleron|bourguignon)\b", "6270", 150, 500),
    FoodRule(r"\bplat de cotes?\b", "6122", 1000, 1000),
    FoodRule(r"\bjambon frais\b", "28102", 2000, 1000),
    FoodRule(r"\b(?:chevreuil|biche)\b", "14005", 1000, 1000),
    FoodRule(r"\bsangliers?\b", "14002", 1000, 1000),
    FoodRule(r"\bcerf\b", "14006", 1000, 1000),
    FoodRule(r"\btripes?\b", "40502", 1000, 500),
    FoodRule(r"\bchoucroute\b", "20116", 1000, 500, analogy="proxy_chou_blanc_pour_chou_fermente"),
    FoodRule(r"\bchapons?\b", "36050", 2000, 1000),
    FoodRule(r"\b(?:oie|oies)\b", "36501", 2000, 1000),
    FoodRule(r"\bcoqs?\b", "36016", 1500, 1000),
    FoodRule(r"\b(?:pigeons?|pigeonneaux?)\b", "36600", 350, 350),
    FoodRule(r"\bpintades?\b", "36700", 1000, 1000),
    FoodRule(r"\b(?:lapins?)\b", "34001", 1000, 500),
    FoodRule(r"\b(?:canards?|canettes?)\b", "36201", 1000, 500),
    FoodRule(r"\b(?:coquilles? saint jacques|noix de saint jacques)\b", "10003", 20, 200),
    FoodRule(r"\b(?:palourdes?)\b", "10017", 10, 200),
    FoodRule(r"\b(?:ecrevisses?)\b", "10030", 20, 200),
    FoodRule(r"\bbananes? plantains?\b", "53100", 200, 200),
    FoodRule(r"\bpruneaux?\b", "13042", 10, 30, "seed"),
    FoodRule(r"\b(?:baguettes?|pains? de campagne|pains?\b(?! de mie))", "7001", 250, 50),
    FoodRule(r"\b(?:clous? de girofle|girofle)\b", "11052", 0.2, 0.2, "spice"),
    FoodRule(r"\b(?:cassonade)\b", "31017", 12, 20, "powder"),
    FoodRule(r"\b(?:sauce de poissons?|nuoc mam)\b", "11194", 15, 15, "sauce"),
    FoodRule(r"\beau de mer\b|\beau salee\b", "18066", 200, 0, "water"),
    FoodRule(r"\bpaupiettes? de veau\b", "25125", 150, 300),
    FoodRule(r"\b(?:nouilles?|vermicelles?) de riz\b.*\bfrai(?:s|ches?)\b", "9901", 150, 150, analogy="proxy_vermicelle_cuit_pour_nouille_fraiche"),
    FoodRule(r"\b(?:nouilles?|vermicelles?) de riz\b", "9100", 200, 200, "grain", "proxy_riz_sec_pour_vermicelle_sec"),
    FoodRule(r"\bpalette\b.*\bporc\b", "28009", 1000, 1000),
    FoodRule(r"\beau de vie\b", "1001", 30, 30, "liquid"),
    FoodRule(r"^(?:(?:verres?|tasses?|bols?) d )?eau(?:\s+(?:tiede|chaude|froide|mineral|minerale))?$", "18066", 200, 0, "water"),
    FoodRule(r"\bsauce\s+d?\s*huitres?\b", "11223", 15, 15, "sauce"),
    FoodRule(r"\bsauce soja\b|\bsoja\s*$", "11104", 15, 15, "sauce"),
    FoodRule(r"\b(?:feuilles? de )?nori\b", "20987", 2.5, 2.5, "nori"),
    FoodRule(r"\b(?:etoiles? de )?badiane\b", "11052", 1, 1, "spice", "proxy_epice_seche_clou_de_girofle"),
    FoodRule(r"\boignons? grelots?\b", "20239", 15, 15),
    FoodRule(r"\bsaucissons? a l ail\b", "30700", 20, 100),
    FoodRule(r"\banchois\b", "26000", 10, 50),
    FoodRule(r"\bfonds? de veau\b", "11169", 10, 10, "powder"),
    FoodRule(r"\bjumbo\b", "11174", 10, 10, "bouillon"),
    FoodRule(r"\bfumets?\b.*\b(?:poisson|crustace)\b", "11303", 100, 100, "liquid"),
    FoodRule(r"\b(?:bouillons?|cubes?|tablettes?)\b.*\b(?:volaille|poule|poulet)\b", "11174", 10, 10, "bouillon"),
    FoodRule(r"\b(?:bouillons?|cubes?|tablettes?)\b.*\b(?:legumes?|vegetal)\b", "11041", 10, 10, "bouillon"),
    FoodRule(r"\b(?:bouillons?|cubes?|tablettes?)\b.*\bboeuf\b", "11001", 10, 10, "bouillon"),
    FoodRule(r"\bbouillons?\b", "11174", 10, 10, "bouillon"),
    FoodRule(r"\bconcentres? de tomates?\b", "20068", 70, 70, "sauce"),
    FoodRule(r"\b(?:coulis|puree) de tomates?\b", "20260", 400, 200, "liquid"),
    FoodRule(r"\b(?:tomates? pelees?|tomates? concassees?|pulpe de tomate)\b", "20385", 400, 400, "liquid"),
    FoodRule(r"\b(?:sauce tomate|passata)\b", "20260", 400, 200, "liquid"),
    FoodRule(r"\blait de coco\b", "18041", 400, 200, "liquid"),
    FoodRule(r"\b(?:vinaigre balsamique)\b", "11091", 15, 15, "liquid"),
    FoodRule(r"\bvinaigre\b", "11018", 15, 15, "liquid"),
    FoodRule(r"\bhuile\b.*\bsesame\b", "17400", 13.5, 13.5, "oil"),
    FoodRule(r"\bhuile\b.*\barachide\b", "17040", 13.5, 13.5, "oil"),
    FoodRule(r"\bhuile\b", "17001", 13.5, 13.5, "oil"),
    FoodRule(r"\bvin rouge\b", "5214", 100, 100, "liquid"),
    FoodRule(r"\bvin blanc\b", "5215", 100, 100, "liquid"),
    FoodRule(r"\bcognac|armagnac\b", "1023", 30, 30, "liquid"),
    FoodRule(r"\bcalvados\b", "1001", 30, 30, "liquid"),
    FoodRule(r"\brhum\b", "1004", 30, 30, "liquid"),
    FoodRule(r"\bbiere\b", "5000", 250, 250, "liquid"),
    FoodRule(r"\b(?:jus de citron vert|jus de lime)\b", "2031", 30, 30, "liquid"),
    FoodRule(r"\bjus de citron\b", "2007", 30, 30, "liquid"),
    FoodRule(r"\bcitrons? verts?|\blimes?\b", "13067", 45, 45),
    FoodRule(r"\bcoriandre\b.*\b(?:graine|moulue|poudre)\b", "11026", 2, 2, "spice"),
    FoodRule(r"\bcoriandre\b", "11094", 20, 5, "herb"),
    FoodRule(r"\bgingembre\b.*\b(?:poudre|moulu|sec)\b", "11006", 5, 2, "spice"),
    FoodRule(r"\bgingembre\b", "11074", 15, 15),
    FoodRule(r"\bciboulette\b", "11003", 20, 5, "herb"),
    FoodRule(r"\bmenthe\b", "11027", 30, 5, "herb"),
    FoodRule(r"\bpersil\b", "11014", 30, 5, "herb"),
    FoodRule(r"\bbasilic\b", "11033", 30, 5, "herb"),
    FoodRule(r"\b(?:fines? herbes?|herbes?)\b", "11014", 30, 5, "herb"),
    FoodRule(r"\bmuscade\b", "11048", 0.5, 0.5, "spice"),
    FoodRule(r"\bcumin\b", "11042", 5, 2, "spice"),
    FoodRule(r"\bcurry\b", "11005", 5, 2, "spice"),
    FoodRule(r"\bpoivre\b", "11015", 0.3, 0.3, "spice"),
    FoodRule(r"^(?:(?:rase|rases) de |de )?(?:gros |fleur de )?sel(?:\s+(?:fin|gros))?$", "11017", 5, 5, "salt"),
    FoodRule(r"\borigan\b", "11035", 5, 2, "herb"),
    FoodRule(r"\bromarin\b", "11068", 5, 2, "herb"),
    FoodRule(r"\bestragon\b", "11050", 5, 2, "herb"),
    FoodRule(r"\b(?:piment de cayenne|piment d espelette)\b", "11088", 5, 1, "spice"),
    FoodRule(r"\bpiments?\b", "20151", 15, 5),
    FoodRule(r"\bsafran\b", "11039", 0.2, 0.2, "spice"),
    FoodRule(r"\bcannelle\b", "11025", 5, 2, "spice"),
    FoodRule(r"\bras el hanout|epices?\b", "11005", 5, 2, "spice"),
    FoodRule(r"\b(?:celeri rave|celeri boule)\b", "20055", 600, 150),
    FoodRule(r"\bceleri\b", "20023", 50, 50),
    FoodRule(r"\bnavets?\b", "20064", 120, 120),
    FoodRule(r"\baubergines?\b", "20053", 300, 300),
    FoodRule(r"\bconcombres?\b", "20019", 300, 300),
    FoodRule(r"\bchou fleur\b", "20016", 600, 600),
    FoodRule(r"\bchou blanc\b", "20116", 700, 700),
    FoodRule(r"\bepinards?\b", "20059", 200, 200),
    FoodRule(r"\b(?:endives?)\b", "20026", 150, 150),
    FoodRule(r"\b(?:brocolis?)\b", "20057", 300, 300),
    FoodRule(r"\bcourgettes?\b", "20020", 196, 196),
    FoodRule(r"\bchampignons?\b", "20056", 20, 200, "mushroom"),
    FoodRule(r"\bpoireaux?\b", "20039", 100, 100),
    FoodRule(r"\b(?:noix)\b(?! de (?:muscade|saint|veau|boeuf|porc|jambon))", "15005", 5, 30, "seed"),
    FoodRule(r"\bechalotes?\b", "20097", 25, 25),
    FoodRule(r"\bharicots? verts?\b", "20061", 200, 200),
    FoodRule(r"\bpatates? douces?\b", "4101", 200, 200),
    FoodRule(r"\bbutternut\b", "20138", 800, 800),
    FoodRule(r"\bavocats?\b", "13004", 130, 130),
    FoodRule(r"\bolives? vertes?\b", "13033", 5, 30),
    FoodRule(r"\bolives? noires?\b", "13032", 5, 30),
    FoodRule(r"\bcornichons?\b", "11004", 20, 30),
    FoodRule(r"\b(?:chair a saucisse)\b", "30051", 400, 400),
    FoodRule(r"\b(?:saucisse de morteau)\b", "30104", 250, 250),
    FoodRule(r"\b(?:saucisse de strasbourg|knack)\b", "30742", 60, 120),
    FoodRule(r"\b(?:saucisses? fumees?)\b", "30102", 100, 200),
    FoodRule(r"\b(?:saucisses?|chipolatas?)\b", "30110", 100, 200),
    FoodRule(r"\bchorizo\b", "30315", 200, 100),
    FoodRule(r"\b(?:bacon)\b", "28727", 25, 50),
    FoodRule(r"\b(?:lard|poitrine fumee)\b", "28501", 40, 100),
    FoodRule(r"\b(?:steaks? haches?|viande hachee)\b", "6254", 125, 400),
    FoodRule(r"\b(?:boeuf|bifteck|entrecote)\b", "6003", 150, 400),
    FoodRule(r"\b(?:filets? mignons? de porc)\b", "28204", 500, 500),
    FoodRule(r"\b(?:porc|cotes? de porc|rotis? de porc)\b", "28100", 150, 500),
    FoodRule(r"\bveau\b", "6521", 150, 400),
    FoodRule(r"\b(?:agneau|mouton)\b", "21504", 150, 400),
    FoodRule(r"\b(?:cuisses? de poulet|pilons? de poulet)\b", "36024", 150, 300),
    FoodRule(r"\b(?:escalopes?|filets?|aiguillettes?) de (?:poulet|dinde)\b", "36017", 150, 300),
    FoodRule(r"\b(?:poulets?|dinde|volaille)\b", "36003", 700, 400),
    FoodRule(r"\b(?:crevettes?)\b", "10021", 12, 150),
    FoodRule(r"\bnems?\b", "25674", 50, 150),
    FoodRule(r"\b(?:gambas)\b", "10021", 20, 150),
    FoodRule(r"\b(?:calamars?|encornets?)\b", "10001", 100, 200),
    FoodRule(r"\b(?:moules?)\b", "10014", 6, 200, "shellfish"),
    FoodRule(r"\b(?:saumon)\b", "26036", 150, 200),
    FoodRule(r"\b(?:thon)\b", "26053", 150, 200),
    FoodRule(r"\b(?:poisson|cabillaud|morue|lieu noir|dorade)\b", "26043", 150, 300),
    FoodRule(r"\b(?:filets? de poissons?|lotte)\b", "26043", 150, 300),
    FoodRule(r"\b(?:feuilles? de brick)\b", "51550", 10, 10, "nori"),
    FoodRule(r"\b(?:pates? feuilletees?)\b", "23424", 230, 230),
    FoodRule(r"\b(?:pates? brisees?)\b", "23414", 230, 230),
    FoodRule(r"\b(?:pate a pizza)\b", "37001", 260, 260),
    FoodRule(r"\b(?:spaghettis?|tagliatelles?|lasagnes?|linguines?|pennes?|macaronis?|coquillettes?|nouilles?)\b", "9810", 100, 100),
    FoodRule(r"\briz\b.*\bcuit\b", "9104", 150, 150),
    FoodRule(r"\briz\b", "9100", 100, 100, "grain"),
    FoodRule(r"\b(?:semoule|couscous)\b", "9610", 100, 100),
    FoodRule(r"\b(?:lentilles?)\b", "20359", 100, 100),
    FoodRule(r"\b(?:haricots? rouges?)\b", "20525", 100, 100),
    FoodRule(r"\b(?:haricots? blancs?)\b", "20501", 100, 100),
    FoodRule(r"\b(?:pois chiches?)\b", "20516", 100, 100),
    FoodRule(r"\b(?:graines? de sesame|sesame)\b", "15010", 5, 10, "seed"),
    FoodRule(r"\b(?:soja frais|pousses? de soja|germes? de soja)\b", "20183", 100, 100),
    FoodRule(r"\b(?:arachides?|cacahuetes?)\b", "15001", 1, 30, "seed"),
    FoodRule(r"\b(?:amandes?)\b", "15000", 5, 30, "seed"),
    FoodRule(r"\b(?:pignons? de pin|pignons?)\b", "15025", 5, 30, "seed"),
    FoodRule(r"\b(?:raisins? secs?)\b", "13046", 5, 30, "seed"),
    FoodRule(r"\b(?:fecule de mais|maizena)\b", "9510", 10, 20, "powder"),
    FoodRule(r"\bfecule\b", "9510", 10, 20, "powder"),
    FoodRule(r"\b(?:levures? chimiques?)\b", "11046", 7, 7, "powder"),
    FoodRule(r"\b(?:levures? de boulanger)\b", "11010", 10, 10, "powder"),
    FoodRule(r"\b(?:moutarde a l ancienne)\b", "11021", 15, 15, "sauce"),
    FoodRule(r"\b(?:harissa)\b", "11112", 15, 15, "sauce"),
    FoodRule(r"\b(?:ketchup)\b", "11008", 15, 15, "sauce"),
    FoodRule(r"\b(?:mayonnaise)\b", "11054", 15, 15, "sauce"),
    FoodRule(r"\b(?:nuoc mam|sauce poisson)\b", "11194", 15, 15, "sauce"),
    FoodRule(r"\b(?:cheddar)\b", "12726", 20, 100),
    FoodRule(r"\b(?:comte)\b", "12110", 30, 100),
    FoodRule(r"\b(?:emmental)\b", "12099", 30, 100),
    FoodRule(r"\b(?:mont d or)\b", "12051", 500, 500),
    FoodRule(r"\b(?:roquefort)\b", "12500", 30, 100),
    FoodRule(r"\b(?:feta)\b", "12066", 30, 100),
    FoodRule(r"\b(?:gruyere)\b", "12114", 30, 100),
    FoodRule(r"\b(?:creme|creme fraiche)\b", "19410", 100, 100, "liquid"),
    FoodRule(r"\b(?:miel)\b", "31008", 15, 15, "sauce"),
    FoodRule(r"\b(?:pains? de mie)\b", "7200", 30, 60),
    FoodRule(r"\boranges?\b", "13034", 130, 130),
    FoodRule(r"\btofu\b", "20904", 100, 100),
    FoodRule(r"\bsake\b", "1026", 30, 30, "liquid"),
    FoodRule(r"\blait\b", "19033", 250, 257.5, "liquid"),
    FoodRule(r"\b(?:sucre)\b", "31016", 5, 20, "powder"),
    FoodRule(r"\b(?:beurre)\b", "16414", 10, 10, "fat"),
    FoodRule(r"\b(?:margarine)\b", "16414", 10, 10, "fat"),
    FoodRule(r"^(?:de |d )?eau(?:\s+(?:tiede|chaude|froide|mineral|minerale))?$", "18066", 200, 0, "water"),
]

# Unknown food quantities are retained only as provisional review information.
GENERIC_UNIT_G = 100.0
GENERIC_DEFAULT_G = 50.0


def _number(value):
    return float(value.replace(",", "."))


SLICE_GRAMS = {"30315": 8, "30317": 8, "28501": 25, "28502": 25,
               "28727": 25, "26037": 30, "12726": 20, "12749": 30,
               "12775": 20, "7259": 25, "7001": 30, "7200": 30}
VOLUME_DENSITIES = {"9436": 0.53, "9810": 0.4, "9610": 0.75,
                    "9100": 0.8, "31016": 0.8, "31008": 1.4}


def _quantity(label, unit_g, default_g, kind, code=""):
    value = unicodedata.normalize("NFKD", label.lower().replace("œ", "oe"))
    value = "".join(c for c in value if not unicodedata.combining(c))
    value = re.sub(r"\s+", " ", re.sub(r"[^a-z0-9.,]+", " ", value)).strip()
    quantity_range = re.search(r"\b(\d+(?:[.,]\d+)?)\s*(kg|g)?\s*(?:a|et)\s*(\d+(?:[.,]\d+)?)\s*(kg|g)\b", value)
    if quantity_range:
        left, left_unit, right, right_unit = quantity_range.groups()
        left_unit = left_unit or right_unit
        return (_number(left) * (1000 if left_unit == "kg" else 1) + _number(right) * (1000 if right_unit == "kg" else 1)) / 2, "intervalle_masse_moyenne"
    mass = explicit_grams(label)
    if mass is not None:
        return mass, "masse_explicite"
    embedded = re.search(r"\b(\d+(?:[.,]\d+)?)\s*(kg|grammes?|gr|g)\b", value)
    if embedded:
        mass = _number(embedded.group(1)) * (1000 if embedded.group(2) == "kg" else 1)
        leading = re.match(r"^(\d+(?:[.,]\d+)?)\s+", value)
        if leading and re.search(r"\b(?:chacun|chacune|par piece|l une|l un)\b", value):
            mass *= _number(leading.group(1))
            return mass, "masse_par_piece_explicite"
        return mass, "masse_dans_libelle"
    volume = re.search(r"\b(\d+(?:[.,]\d+)?)\s*(ml|cl|dl|l)\b", value)
    if volume:
        ml = _number(volume.group(1)) * {"ml": 1, "cl": 10, "dl": 100, "l": 1000}[volume.group(2)]
        if kind == "shellfish":
            return ml * 0.2, "volume_coquillages_proxy_20pct_chair"
        if kind == "bouillon":
            return ml, "bouillon_reconstitue_volume"
        density = VOLUME_DENSITIES.get(code, {"oil": 0.9, "grain": 0.8, "powder": 0.8}.get(kind, 1))
        return ml * density, "volume_converti_densite_supposee"
    spoon = re.search(r"^\s*(\d+(?:[.,]\d+)?)\s+(?:(petites?|grosses?)\s+)?cuilleres?(?:\s+(?:a|de)\s+(soupe|cafe|the))?\b", value)
    if spoon:
        tablespoon = {"oil": 13.5, "herb": 3, "spice": 6, "powder": 8,
                      "seed": 10, "fat": 14, "nut_butter": 16, "sauce": 15, "liquid": 15}.get(kind, 12)
        small = bool(spoon.group(2) and spoon.group(2).startswith("petit")) or spoon.group(3) in {"cafe", "the"}
        return _number(spoon.group(1)) * tablespoon * (1 / 3 if small else 1), "cuillere_par_famille_supposee"
    pinch = re.match(r"^\s*(\d+(?:[.,]\d+)?)\s+(?:(?:grosse|petite)s?\s+)?pincees?\b", value)
    if pinch:
        return _number(pinch.group(1)) * 0.3, "pincee_0_3g_supposee"
    count = re.match(r"^\s*(\d+(?:[.,]\d+)?)\b", value)
    if count:
        n = _number(count.group(1))
        rest = value[count.end():].strip()
        small = bool(re.match(r"^petit", rest))
        large = bool(re.match(r"^(?:grand|gros)", rest))
        rest = re.sub(r"^(?:petits?|petites?|grands?|grandes?|gros|grosses?|beaux|belles?|bonne?s?|fines?)\s+(?=(?:tranches?|verres?|tasses?|bols?|poignees?|branches?|brins?)\b)", "", rest)
        if re.match(r"^(?:pointes?|tours?)\b", rest):
            return n * (0.05 if rest.startswith("tour") else 0.2), "pointe_tour_tres_petite_quantite_supposee"
        if re.match(r"^tetes?\b", rest) and code == "11000":
            return n * 35, "tete_ail_35g_supposee"
        if re.match(r"^(?:cubes?|tablettes?)\b", rest):
            return n * 10, "cube_10g_suppose"
        if re.match(r"^(?:verres?|tasses?|bols?)\b", rest):
            volume = (100 if small else 250 if large else 200) if rest.startswith("verre") else 240
            density = VOLUME_DENSITIES.get(code, {"oil": 0.9, "grain": 0.8, "powder": 0.8, "seed": 0.6}.get(kind, 1))
            return n * volume * density, "verre_tasse_volume_suppose"
        if re.match(r"^boites?\b", rest):
            return n * (230 if kind == "mushroom" else unit_g), "boite_masse_supposee"
        if re.match(r"^(?:petites?|grosses?)\s+boites?\b", rest):
            return n * ((115 if rest.startswith("petit") else 460) if kind == "mushroom" else unit_g), "boite_taille_masse_supposee"
        if re.match(r"^bouteilles?\b", rest):
            return n * 750, "bouteille_75cl_supposee"
        if re.match(r"^briques?\b", rest):
            return n * 200, "brique_200ml_supposee"
        if re.match(r"^barquettes?\b", rest):
            return n * 250, "barquette_250g_supposee"
        if re.match(r"^grains?\b", rest):
            return n * (0.05 if code == "11015" else 0.2), "grain_epice_masse_supposee"
        if re.match(r"^sachets?\b", rest):
            return n * (7 if kind == "powder" else unit_g), "sachet_masse_supposee"
        if re.match(r"^pots?\b", rest):
            return n * (200 if kind == "liquid" else unit_g), "pot_masse_supposee"
        if re.match(r"^(?:bouquets?|bottes?)\b", rest):
            return n * (30 if kind == "herb" else unit_g), "bouquet_masse_supposee"
        if re.match(r"^(?:branches?|brins?|feuilles?)\b", rest):
            return n * (unit_g if kind in {"nori", "leaf", "lasagne", "dumpling"} else 2 if kind == "herb" else min(unit_g, 50)), "branche_feuille_masse_supposee"
        if re.match(r"^tranches?\b", rest):
            return n * SLICE_GRAMS.get(code, 25 if kind in {"fat", "seed"} else min(unit_g, 40)), "tranche_masse_supposee"
        if re.match(r"^poignees?\b", rest):
            return n * (30 if kind in {"herb", "seed"} else 50), "poignee_masse_supposee"
        if re.match(r"^(?:filets?|traits?)\b", rest) and kind == "oil":
            return n * 4.5, "filet_huile_4_5g_suppose"
        if re.match(r"^(?:gouttes?)\b", rest):
            return n * 0.05, "goutte_0_05g_supposee"
        uncountable = kind in {"powder", "grain", "sauce", "fat", "oil", "nut_butter", "liquid"} or code in {"20068", "19410", "19417", "31008", "31016"}
        if (n >= 20 and uncountable) or (n >= 100 and kind == "solid"):
            return n, "nombre_sans_unite_suppose_grammes"
        return n * unit_g, "unite_par_famille_supposee"
    return default_g, "quantite_absente_par_famille_supposee"


def _select_rule(query):
    # Prefer the principal food (leftmost match), then the most specific
    # phrase at that position. A later word such as 'olive' in 'huile d olive'
    # must never override the food head 'huile'.
    matches = [(match.start(), -len(match.group()), index, rule)
               for index, rule in enumerate(RULES)
               if (match := re.search(rule.pattern, query))]
    if not matches:
        return None
    start, _, _, rule = min(matches, key=lambda x: x[:3])
    # Do not silently replace an unknown composite or animal organ with a
    # named subingredient or the whole animal further along the label.
    if start > 0 and re.match(r"^(?:sauce|soupe|puree|bouillon|creme|jus|huile|beurre|rognons?|cervelle|ris|foies?|gesiers?)\b", query):
        return None
    if re.match(r"^(?:lait|creme) de (?:soja|amande|avoine|riz|cajou)\b", query):
        return None
    return rule


_CIQUAL_INDEX = {}
_CIQUAL_ID = None


def _ciqual_exact(query, ciqual):
    """Use a same-name Ciqual food only; reject fuzzy token-only matches."""
    global _CIQUAL_ID
    if len(query) < 4:
        return None
    if _CIQUAL_ID != id(ciqual):
        _CIQUAL_INDEX.clear()
        _CIQUAL_ID = id(ciqual)
        for food in ciqual.values():
            if not food.get("name") or not food.get("code"):
                continue
            try:
                kcal = float(food["kcal_100g"])
            except (ValueError, KeyError):
                continue
            if not 0 <= kcal <= 1000:
                continue
            primary = normalize(food["name"].split(",", 1)[0])
            name = normalize(food["name"])
            score = (2 if " cru" in name or " crue" in name else 0) - (2 if " cuit" in name or " cuite" in name else 0)
            _CIQUAL_INDEX.setdefault(primary, []).append((score, food))
    candidates = _CIQUAL_INDEX.get(query, [])
    if not candidates:
        return None
    candidates.sort(key=lambda pair: (-pair[0], pair[1]["code"]))
    return candidates[0][1]


def estimate_fallback(label, ciqual, preferred=None):
    query = ingredient_query(label)
    rule = _select_rule(query)
    if re.fullmatch(r"poissons?", query) and "cuillere" in normalize(label):
        rule = FoodRule("", "11194", 15, 15, "sauce")
    food = ciqual.get(preferred.code) if preferred else (ciqual.get(rule.code) if rule else None)
    if preferred:
        rule = preferred
    if rule and food:
        try:
            density = float(food["kcal_100g"])
            if not math.isfinite(density) or not 0 <= density <= 1000:
                food = None
        except (ValueError, KeyError, TypeError):
            food = None
    if food:
        code = rule.code
        unit_g, default_g, kind = rule.unit_g, rule.default_g, rule.kind
        source = "ciqual_famille_approx"
        assumption = "aliment_famille_supposee: " + food.get("name", "")
        if rule.analogy:
            source = "ciqual_proxy_aliment_proche"
            assumption += "; " + rule.analogy
    else:
        exact = _ciqual_exact(query, ciqual)
        if exact:
            code = exact["code"]
            density = float(exact["kcal_100g"])
            unit_g, default_g, kind = 100, 100, "solid"
            source = "ciqual_nom_exact_approx"
            assumption = "variante_ciqual_supposee: " + exact.get("name", "")
        else:
            code = ""
            density = None
            unit_g, default_g, kind = GENERIC_UNIT_G, GENERIC_DEFAULT_G, "solid"
            source = "unknown"
            assumption = "aliment_non_identifie_a_verifier"
    raw_label = normalize(label)
    canned_codes = {"20525": "20524", "20501": "20511", "20516": "20532", "20359": "20510", "26053": "26039", "20056": "20079"}
    if code in canned_codes and re.search(r"\b(?:boites?|conserve|appertis|egouttes?)\b", raw_label):
        prepared = ciqual.get(canned_codes[code])
        if prepared and prepared.get("kcal_100g"):
            code, density = prepared["code"], float(prepared["kcal_100g"])
            unit_g = 140 if code == "26039" else 250
            assumption = "conserve_egouttee_supposee: " + prepared.get("name", "")
    grams, method = _quantity(label, unit_g, default_g, kind, code)
    raw_grams = None
    if kind in {"bone_duck", "bone_poultry", "bone_fish"} and not re.search(r"\b(?:desosse|sans os)\b", query):
        raw_grams = grams
        factor = 0.60 if kind == "bone_fish" else 0.70
        grams *= factor
        assumption += f"; rendement_comestible_{int(factor * 100)}pct_hypothese"
    if raw_grams is None and re.search(r"\b(?:oie|chapon|coq|pigeon|pigeonneau|pintade|lapin|canette|ecrevisse|moule|palourde)s?\b", query) and not re.search(r"\b(?:desosse|decortique|chair|filet)s?\b", query):
        assumption += "; masse_brute_possible_avec_os_ou_coquille_a_verifier"
    if code == "11169" and (method == "volume_converti_densite_supposee" or
                            (method == "verre_tasse_volume_suppose")):
        prepared = ciqual.get("11304")
        if prepared and prepared.get("kcal_100g"):
            code, density = "11304", float(prepared["kcal_100g"])
            assumption = "fond_de_veau_reconstitue_suppose"
    if kind == "bouillon" and method in {"bouillon_reconstitue_volume", "verre_tasse_volume_suppose"}:
        # A volume denotes ready-to-use broth, not dry stock powder.
        broth_code = {"11174": "25947", "11041": "25948", "11001": "25930"}.get(code, "25947")
        broth = ciqual.get(broth_code)
        if broth and broth.get("kcal_100g"):
            code, density = broth_code, float(broth["kcal_100g"])
            assumption = "bouillon_reconstitue_suppose"
    result = {
        "ingredient": label, "statut": "estime" if density is not None else "non_resolu", "methode": method,
        "masse_g": round(grams, 2), "code_ciqual": code,
        "hypothese_aliment": assumption, "source_estimation": source,
        "kcal_100g_utilise": round(density, 2) if density is not None else None,
        "kcal": round(grams * density / 100, 2) if density is not None else None,
    }
    if density is None:
        result["raison"] = "aliment_non_identifie"
    if raw_grams is not None:
        result["masse_brute_avec_os_g"] = round(raw_grams, 2)
    return result
