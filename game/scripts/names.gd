class_name Names
extends RefCounted
## Names for whoever is not a real person: Somali first names, each with a nickname, the way friends give them.

const ALL := ["Cali Two Goats", "Cabdi Big Sambusa", "Faarax Long Legs", "Warsame Wet Socks", "Guuleed No Shoes", "Xasan Loud Sneeze", "Maxamed Tea First", "Cismaan Slow Camel",
	"Yuusuf Banana Boss", "Jaamac Late Again", "Axmed Sleepy Goat", "Bashiir Double Lunch", "Cumar Fish Pocket", "Daahir Sand Teeth", "Geeddi Lost Again", "Hirsi Hot Tea",
	"Ibraahim Broken Umbrella", "Khaliif Extra Rice", "Liibaan Moon Walker", "Maxamuud Left Sandal", "Nuur Night Snack", "Cawaale Lucky Bucket", "Rooble Rain Maker", "Saalax Shiny Head",
	"Siyaad Seven Naps", "Shire Short Cut", "Taakow Thunder Feet", "Xirsi Hiccup", "Zakariye Zero Water", "Diiriye Dusty Knees", "Samatar Sugar Spoon", "Magan Mango Thief",
	"Cabdulle Squeaky Door", "Idiris Itchy Beard", "Koshin Camel Breath", "Aadan Early Bird", "Qaasim Quick Nap", "Suldaan Small Boat", "Raage Radio Voice", "Mahad Money Later",
	"Faysal Flat Tire", "Sharmaarke Chicken Chaser"]

static func some(n: int) -> Array:
	## So many different names.
	var bag := ALL.duplicate()
	bag.shuffle()
	return bag.slice(0, n)
