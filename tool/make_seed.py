"""Generates assets/data/seed.json: fictional demo data for the Medical Store web app.
Run: python tool/make_seed.py"""
import json, random, io, os
random.seed(20261218)

# name | form | pack | MRP (rupees) | prescription needed
CATALOG = {
 "Pain & Fever": """Paracetamol 500 mg|Tablet|Strip of 15|32|0
Paracetamol 650 mg|Tablet|Strip of 15|34|0
Paracetamol 250 mg/5 ml|Syrup|60 ml bottle|42|0
Paracetamol 125 mg|Drops|15 ml bottle|38|0
Ibuprofen 200 mg|Tablet|Strip of 10|18|0
Ibuprofen 400 mg|Tablet|Strip of 15|28|0
Ibuprofen 100 mg/5 ml|Syrup|100 ml bottle|46|0
Diclofenac 50 mg|Tablet|Strip of 10|24|1
Diclofenac 1% Gel|Gel|30 g tube|95|0
Aceclofenac 100 mg|Tablet|Strip of 10|58|1
Aceclofenac + Paracetamol|Tablet|Strip of 10|72|1
Naproxen 250 mg|Tablet|Strip of 10|49|1
Naproxen 500 mg|Tablet|Strip of 10|88|1
Mefenamic Acid 250 mg|Capsule|Strip of 10|31|0
Mefenamic Acid 500 mg|Tablet|Strip of 10|44|0
Tramadol 50 mg|Capsule|Strip of 10|76|1
Ketorolac 10 mg|Tablet|Strip of 10|64|1
Etoricoxib 90 mg|Tablet|Strip of 10|142|1
Aspirin 325 mg|Tablet|Strip of 14|12|0
Methyl Salicylate Pain Spray|Spray|55 g can|165|0""",
 "Antibiotics": """Amoxicillin 250 mg|Capsule|Strip of 10|38|1
Amoxicillin 500 mg|Capsule|Strip of 10|72|1
Amoxicillin 125 mg/5 ml|Dry Syrup|60 ml bottle|48|1
Amoxicillin + Clavulanate 625 mg|Tablet|Strip of 10|204|1
Amoxicillin + Clavulanate 228 mg/5 ml|Dry Syrup|30 ml bottle|112|1
Azithromycin 250 mg|Tablet|Strip of 6|74|1
Azithromycin 500 mg|Tablet|Strip of 3|118|1
Azithromycin 200 mg/5 ml|Suspension|15 ml bottle|62|1
Cefixime 200 mg|Tablet|Strip of 10|108|1
Cefixime 100 mg/5 ml|Dry Syrup|30 ml bottle|84|1
Cefuroxime 500 mg|Tablet|Strip of 10|330|1
Cephalexin 500 mg|Capsule|Strip of 10|152|1
Ciprofloxacin 250 mg|Tablet|Strip of 10|36|1
Ciprofloxacin 500 mg|Tablet|Strip of 10|62|1
Levofloxacin 500 mg|Tablet|Strip of 10|98|1
Ofloxacin 200 mg|Tablet|Strip of 10|68|1
Doxycycline 100 mg|Capsule|Strip of 10|54|1
Metronidazole 400 mg|Tablet|Strip of 15|26|1
Metronidazole 200 mg/5 ml|Suspension|60 ml bottle|34|1
Clindamycin 300 mg|Capsule|Strip of 10|186|1
Nitrofurantoin 100 mg|Capsule|Strip of 10|92|1
Linezolid 600 mg|Tablet|Strip of 10|410|1""",
 "Stomach & Digestion": """Pantoprazole 40 mg|Tablet|Strip of 15|128|1
Pantoprazole + Domperidone|Capsule|Strip of 15|176|1
Omeprazole 20 mg|Capsule|Strip of 15|58|0
Rabeprazole 20 mg|Tablet|Strip of 15|112|1
Esomeprazole 40 mg|Tablet|Strip of 15|146|1
Ranitidine 150 mg|Tablet|Strip of 30|42|0
Famotidine 40 mg|Tablet|Strip of 14|48|0
Antacid Gel Mint|Suspension|170 ml bottle|118|0
Antacid Chewable|Tablet|Strip of 12|24|0
Domperidone 10 mg|Tablet|Strip of 10|32|1
Ondansetron 4 mg|Tablet|Strip of 10|52|1
Ondansetron 2 mg/5 ml|Syrup|30 ml bottle|44|1
Loperamide 2 mg|Capsule|Strip of 10|28|0
Oral Rehydration Salts Orange|Powder|21 g sachet|22|0
Probiotic Capsules|Capsule|Strip of 10|135|0
Lactulose 10 g/15 ml|Syrup|200 ml bottle|248|0
Isabgol Husk|Powder|100 g pack|140|0
Bisacodyl 5 mg|Tablet|Strip of 10|14|0
Dicyclomine 10 mg|Tablet|Strip of 10|36|1
Simethicone 40 mg|Drops|15 ml bottle|78|0""",
 "Allergy": """Cetirizine 10 mg|Tablet|Strip of 10|18|0
Cetirizine 5 mg/5 ml|Syrup|60 ml bottle|46|0
Levocetirizine 5 mg|Tablet|Strip of 10|42|0
Levocetirizine + Montelukast|Tablet|Strip of 10|168|1
Loratadine 10 mg|Tablet|Strip of 10|56|0
Fexofenadine 120 mg|Tablet|Strip of 10|148|0
Fexofenadine 180 mg|Tablet|Strip of 10|198|0
Chlorpheniramine 4 mg|Tablet|Strip of 10|9|0
Hydroxyzine 25 mg|Tablet|Strip of 15|74|1
Desloratadine 5 mg|Tablet|Strip of 10|92|0
Calamine Lotion|Lotion|100 ml bottle|88|0
Fluticasone Nasal Spray|Nasal Spray|120 doses|342|1""",
 "Cough & Cold": """Dextromethorphan Cough Syrup|Syrup|100 ml bottle|108|0
Ambroxol 30 mg/5 ml|Syrup|100 ml bottle|96|0
Guaifenesin Expectorant|Syrup|100 ml bottle|102|0
Bromhexine 8 mg|Tablet|Strip of 10|26|0
Herbal Cough Syrup Tulsi|Syrup|100 ml bottle|115|0
Honey Ginger Lozenges|Lozenge|Pack of 8|35|0
Menthol Throat Lozenges|Lozenge|Pack of 8|30|0
Cold Relief Tablets|Tablet|Strip of 10|44|0
Phenylephrine + Chlorpheniramine|Syrup|60 ml bottle|72|0
Xylometazoline 0.1% Nasal Drops|Nasal Drops|10 ml bottle|68|0
Saline Nasal Spray|Nasal Spray|30 ml bottle|92|0
Saline Nasal Drops Baby|Nasal Drops|15 ml bottle|54|0
Vapour Rub|Balm|25 g jar|82|0
Steam Inhalation Capsules|Capsule|Strip of 10|48|0
Menthol Inhaler Stick|Inhaler|1 unit|58|0
Povidone Iodine Gargle|Gargle|100 ml bottle|124|0""",
 "Heart & Blood Pressure": """Amlodipine 5 mg|Tablet|Strip of 15|38|1
Amlodipine 10 mg|Tablet|Strip of 15|64|1
Telmisartan 40 mg|Tablet|Strip of 15|98|1
Telmisartan 80 mg|Tablet|Strip of 15|168|1
Telmisartan + Amlodipine|Tablet|Strip of 15|172|1
Losartan 50 mg|Tablet|Strip of 15|84|1
Losartan + Hydrochlorothiazide|Tablet|Strip of 15|118|1
Atenolol 50 mg|Tablet|Strip of 14|32|1
Metoprolol 25 mg|Tablet|Strip of 15|52|1
Metoprolol 50 mg|Tablet|Strip of 15|86|1
Ramipril 5 mg|Tablet|Strip of 10|94|1
Enalapril 5 mg|Tablet|Strip of 15|46|1
Atorvastatin 10 mg|Tablet|Strip of 15|92|1
Atorvastatin 20 mg|Tablet|Strip of 15|164|1
Rosuvastatin 10 mg|Tablet|Strip of 15|212|1
Rosuvastatin 20 mg|Tablet|Strip of 15|348|1
Clopidogrel 75 mg|Tablet|Strip of 15|108|1
Aspirin 75 mg|Tablet|Strip of 14|6|1
Aspirin + Atorvastatin|Capsule|Strip of 10|74|1
Furosemide 40 mg|Tablet|Strip of 15|14|1
Isosorbide Mononitrate 20 mg|Tablet|Strip of 10|58|1
Nitroglycerin 2.6 mg|Tablet|Bottle of 30|172|1""",
 "Diabetes": """Metformin 500 mg|Tablet|Strip of 20|28|1
Metformin 850 mg|Tablet|Strip of 15|36|1
Metformin SR 1000 mg|Tablet|Strip of 15|62|1
Glimepiride 1 mg|Tablet|Strip of 15|58|1
Glimepiride 2 mg|Tablet|Strip of 15|96|1
Glimepiride + Metformin|Tablet|Strip of 15|132|1
Gliclazide 80 mg|Tablet|Strip of 15|78|1
Sitagliptin 100 mg|Tablet|Strip of 10|298|1
Vildagliptin 50 mg|Tablet|Strip of 15|246|1
Teneligliptin 20 mg|Tablet|Strip of 15|158|1
Dapagliflozin 10 mg|Tablet|Strip of 14|224|1
Voglibose 0.3 mg|Tablet|Strip of 15|136|1
Pioglitazone 15 mg|Tablet|Strip of 15|88|1
Glucometer Test Strips|Device|Box of 50|899|0
Lancets 30G|Device|Box of 100|240|0
Insulin Syringes 1 ml|Device|Pack of 10|95|0""",
 "Vitamins & Supplements": """Vitamin C 500 mg Chewable|Tablet|Strip of 15|38|0
Vitamin D3 60000 IU|Capsule|Strip of 4|124|0
Vitamin D3 1000 IU|Tablet|Bottle of 60|285|0
Vitamin B Complex|Capsule|Strip of 15|42|0
Vitamin B12 1500 mcg|Tablet|Strip of 10|128|0
Vitamin E 400 IU|Capsule|Strip of 10|36|0
Multivitamin Daily|Tablet|Bottle of 30|320|0
Multivitamin Syrup Kids|Syrup|200 ml bottle|165|0
Calcium + Vitamin D3|Tablet|Strip of 15|112|0
Calcium Carbonate 500 mg|Tablet|Strip of 15|64|0
Iron + Folic Acid|Tablet|Strip of 15|48|0
Iron Syrup|Syrup|200 ml bottle|138|0
Folic Acid 5 mg|Tablet|Strip of 30|52|0
Zinc 50 mg|Tablet|Strip of 10|44|0
Omega-3 Fish Oil 1000 mg|Capsule|Bottle of 60|540|0
Biotin 10 mg|Tablet|Strip of 10|178|0
Magnesium 250 mg|Tablet|Strip of 15|162|0
Protein Powder Vanilla|Powder|400 g jar|625|0
Electrolyte Powder Lemon|Powder|Pack of 5 sachets|110|0
Melatonin 3 mg|Tablet|Strip of 10|146|0""",
 "Skin Care": """Clotrimazole 1% Cream|Cream|15 g tube|72|0
Clotrimazole Dusting Powder|Powder|75 g bottle|118|0
Terbinafine 1% Cream|Cream|10 g tube|112|0
Ketoconazole 2% Shampoo|Shampoo|75 ml bottle|298|0
Mupirocin 2% Ointment|Ointment|5 g tube|124|1
Fusidic Acid 2% Cream|Cream|10 g tube|136|1
Hydrocortisone 1% Cream|Cream|15 g tube|58|0
Betamethasone 0.1% Cream|Cream|20 g tube|46|1
Silver Sulfadiazine 1% Cream|Cream|25 g tube|84|0
Benzoyl Peroxide 2.5% Gel|Gel|20 g tube|148|0
Adapalene 0.1% Gel|Gel|15 g tube|236|1
Permethrin 5% Cream|Cream|30 g tube|92|0
Aloe Vera Gel|Gel|100 g tube|130|0
Moisturising Lotion|Lotion|200 ml bottle|245|0
Sunscreen SPF 50|Lotion|50 g tube|395|0
Petroleum Jelly|Ointment|50 g jar|60|0""",
 "Eye & Ear": """Carboxymethylcellulose 0.5% Eye Drops|Eye Drops|10 ml bottle|142|0
Moxifloxacin 0.5% Eye Drops|Eye Drops|5 ml bottle|118|1
Ciprofloxacin 0.3% Eye/Ear Drops|Eye Drops|10 ml bottle|24|1
Tobramycin 0.3% Eye Drops|Eye Drops|5 ml bottle|86|1
Olopatadine 0.1% Eye Drops|Eye Drops|5 ml bottle|132|1
Timolol 0.5% Eye Drops|Eye Drops|5 ml bottle|64|1
Chloramphenicol Eye Ointment|Ointment|5 g tube|42|1
Wax Softening Ear Drops|Ear Drops|10 ml bottle|78|0
Ofloxacin Ear Drops|Ear Drops|10 ml bottle|68|1
Sterile Eye Wash|Solution|100 ml bottle|155|0""",
 "Respiratory": """Salbutamol 100 mcg Inhaler|Inhaler|200 doses|148|1
Salbutamol 4 mg|Tablet|Strip of 15|12|1
Salbutamol 2 mg/5 ml|Syrup|100 ml bottle|28|1
Budesonide 200 mcg Inhaler|Inhaler|200 doses|362|1
Formoterol + Budesonide Inhaler|Inhaler|120 doses|428|1
Montelukast 10 mg|Tablet|Strip of 15|186|1
Montelukast 4 mg Chewable|Tablet|Strip of 10|112|1
Theophylline 300 mg|Tablet|Strip of 10|32|1
Levosalbutamol Respules|Respules|Pack of 5|56|1
Inhaler Spacer|Device|1 unit|310|0""",
 "First Aid & Surgical": """Adhesive Bandages Assorted|Dressing|Box of 20|40|0
Cotton Roll 100 g|Dressing|1 roll|58|0
Gauze Swabs Sterile|Dressing|Pack of 10|34|0
Crepe Bandage 10 cm|Dressing|1 roll|165|0
Micropore Tape 1 inch|Dressing|1 roll|62|0
Povidone Iodine 5% Solution|Solution|100 ml bottle|94|0
Povidone Iodine 10% Ointment|Ointment|15 g tube|52|0
Antiseptic Liquid|Solution|250 ml bottle|136|0
Hand Sanitizer 70%|Gel|100 ml bottle|50|0
Surgical Spirit|Solution|100 ml bottle|44|0
Disposable Gloves Medium|Device|Box of 100|420|0
3-Ply Face Masks|Device|Box of 50|150|0
Digital Thermometer|Device|1 unit|199|0
Hot Water Bag|Device|1 unit|285|0
Instant Ice Pack|Device|1 unit|120|0
Burn Relief Gel|Gel|20 g tube|98|0""",
}

SUPPLIERS = [
 ("Harpreet Sandhu", "Sutlej Pharma Distributors", "Chandigarh"),
 ("Neha Bansal", "Aravali Medico Agencies", "Panchkula"),
 ("Rohit Khanna", "Tricity Healthcare Supplies", "Mohali"),
 ("Gurleen Kaur", "Doaba Drug House", "Jalandhar"),
 ("Vikram Sethi", "Shivalik Surgicals", "Zirakpur"),
 ("Anjali Mehta", "Greenleaf Wellness Traders", "Ludhiana"),
 ("Manpreet Gill", "Malwa Medicine Mart", "Patiala"),
 ("Sahil Arora", "Northline Pharma Wholesale", "Ambala"),
]
MAKERS = ["Aravali Labs", "Sutlej Remedies", "Shivalik Biotech", "Doaba Formulations", "Himgiri Pharma", "Kaveri Lifesciences", "Nilgiri Healthcare", "Satluj Generics"]
# which suppliers mainly carry which category
SUP_FOR = {"Pain & Fever": [1, 3], "Antibiotics": [1, 8], "Stomach & Digestion": [2, 4], "Allergy": [2, 7], "Cough & Cold": [4, 7],
           "Heart & Blood Pressure": [3, 8], "Diabetes": [3, 8], "Vitamins & Supplements": [6, 2], "Skin Care": [6, 7],
           "Eye & Ear": [4, 1], "Respiratory": [8, 3], "First Aid & Surgical": [5, 5]}

suppliers = [{"id": i + 1, "name": n, "agency": a, "city": c, "phone": "+91 55502 %05d" % (100 + i * 37),
              "email": a.lower().replace(" ", ".")[:18].rstrip(".") + "@example.com"} for i, (n, a, c) in enumerate(SUPPLIERS)]

medicines, mid = [], 0
for ci, (cat, block) in enumerate(CATALOG.items()):
    for li, line in enumerate(block.strip().split("\n")):
        name, form, pack, mrp, rx = line.split("|"); mrp = float(mrp); mid += 1
        r = random.random()
        reorder = random.choice([10, 15, 20, 25, 30]) if mrp < 300 else random.choice([5, 8, 10])
        if r < 0.05: qty = 0                                   # out of stock
        elif r < 0.17: qty = random.randint(1, max(2, reorder - 1))  # low stock
        else: qty = random.randint(reorder + 5, reorder * 6)
        e = random.random()
        if e < 0.03: exp = -random.randint(5, 40)              # already expired
        elif e < 0.12: exp = random.randint(6, 58)             # expiring within 60 days
        else: exp = random.randint(120, 900)
        medicines.append({"id": mid, "name": name, "category": cat, "form": form, "pack": pack,
            "manufacturer": random.choice(MAKERS), "supplierId": random.choice(SUP_FOR[cat]),
            "batch": "%s%02d%03d" % ("ABCDEFGHJKLM"[ci], random.randint(24, 26), random.randint(1, 999)),
            "expiryInDays": exp, "quantity": qty, "reorderLevel": reorder,
            "purchasePrice": round(mrp * random.uniform(0.68, 0.82), 2), "mrp": mrp,
            "rack": "%s-%d" % ("ABCDEFGHJKLM"[ci], li // 5 + 1), "prescription": rx == "1"})
assert len(medicines) == 200 and len({m["name"] for m in medicines}) == 200, len(medicines)

CUSTOMERS = ["Walk-in customer"] * 6 + ["Riya Malhotra", "Karan Verma", "Sunita Devi", "Arjun Saini", "Pooja Sharma", "Mohit Chawla", "Jasleen Kaur", "Deepak Rana", "Meenakshi Joshi", "Tarun Bhatt"]
popular = [m for m in medicines if not m["prescription"] or m["mrp"] < 150]
sales, sid = [], 0
for day in range(29, -1, -1):
    for _ in range(random.randint(2, 6) + (2 if day % 7 in (0, 6) else 0)):
        sid += 1
        picks = random.sample(popular, random.randint(1, 4))
        items = [{"medicineId": m["id"], "name": m["name"], "quantity": random.randint(1, 3), "price": m["mrp"]} for m in picks]
        sales.append({"id": sid, "daysAgo": day, "minuteOfDay": random.randint(9 * 60 + 10, 20 * 60 + 50),
                      "customer": random.choice(CUSTOMERS), "payment": random.choice(["Cash", "UPI", "UPI", "Card"]),
                      "discountPercent": random.choice([0, 0, 0, 5, 10]), "items": items})
purchases, pid = [], 0
for day in sorted(random.sample(range(1, 60), 14), reverse=True):
    pid += 1
    sup = random.choice(suppliers)
    own = [m for m in medicines if m["supplierId"] == sup["id"]] or medicines
    picks = random.sample(own, min(len(own), random.randint(3, 7)))
    items = [{"medicineId": m["id"], "name": m["name"], "quantity": random.choice([20, 30, 40, 50, 60, 100]), "price": m["purchasePrice"]} for m in picks]
    purchases.append({"id": pid, "daysAgo": day, "minuteOfDay": random.randint(10 * 60, 17 * 60), "supplierId": sup["id"],
                      "invoiceNo": "INV-%d" % random.randint(1000, 9999), "items": items})

out = {"version": 1, "note": "Fictional demo data. Suppliers, customers, batches and prices are made up; medicine names are common generic names.",
       "categories": list(CATALOG), "suppliers": suppliers, "medicines": medicines, "sales": sales, "purchases": purchases}
p = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "data", "seed.json")
io.open(p, "w", encoding="utf-8", newline="\n").write(json.dumps(out, ensure_ascii=False, separators=(",", ":")))
import collections
print("medicines", len(medicines), dict(collections.Counter(m["category"] for m in medicines)))
print("out of stock", sum(m["quantity"] == 0 for m in medicines), "low", sum(0 < m["quantity"] <= m["reorderLevel"] for m in medicines),
      "expired", sum(m["expiryInDays"] < 0 for m in medicines), "expiring<60d", sum(0 <= m["expiryInDays"] <= 60 for m in medicines))
print("suppliers", len(suppliers), "sales", len(sales), "purchases", len(purchases), "bytes", os.path.getsize(p))
print("forms", sorted({m["form"] for m in medicines}))
