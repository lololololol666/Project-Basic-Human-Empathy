extends RefCounted
## Fictional name pools. Changing any pool changes generation output:
## bump Generator.VERSION when you do.

const FIRST := ["Mara","Elias","Nadia","Theo","Avery","Iris","Jules","Sana","Lena","Devon",
	"Niko","Ari","Mina","Ravi","Rowan","Tessa","Micah","Sofia","Callum","Priya",
	"Dario","Yuki","Noor","Felix","Ingrid","Omar","Celeste","Bram","Anika","Luca",
	"Harper","Kofi","Marisol","Stellan","Juno","Idris","Petra","Mateo","Wren","Soren",
	"Leila","Gideon","Amara","Kasper","Vera","Tobias","Imani","Rhys"]
const LAST := ["Chen","Vale","Morrow","Park","Reed","Sato","Khan","Cross","Diaz","Brooks",
	"Novak","Shaw","Ellis","Singh","Bell","Ford","Okafor","Lindqvist","Marek","Duarte",
	"Whitlock","Haddad","Kessler","Orlov","Fairbanks","Mbeki","Castellan","Nguyen","Petrov","Sorensen",
	"Ashby","Rourke","Tanaka","Vasquez","Holloway","Ibarra","Kowalski","Larkin","Moreau","Ozturk",
	"Quill","Ramsey","Stroud","Thorne","Ueda","Varga","Winslow","Yilmaz"]
const COMPANY_HEAD := ["Meridian","Aster","Northline","Vireo","Kestrel","Cinder","Halcyon","Orchid",
	"Palewater","Greyfield","Lumen","Sable"]
const COMPANY_TAIL := ["Dynamics","Systems","Industries","Technologies","Group","Holdings"]
const INDUSTRIES := {
	"logistics": "Moves freight and keeps its schedules to itself.",
	"biotechnology": "Runs laboratory research under contract.",
	"software": "Builds back-office software for other businesses.",
	"manufacturing": "Makes components that end up inside other products.",
	"consulting": "Sells advice and discretion to private clients."}
const STREETS := ["Alder","Brine","Copper","Dray","Ember","Foundry","Gallows","Harrow",
	"Ivy","Juniper","Kiln","Lantern","Mercer","Nettle","Orchard","Pike"]
const SHOPS := ["Cafe","Electronics Store","Convenience Store","Laundromat","Hardware Shop"]

## Department name -> job titles for non-managers.
const DEPARTMENTS := {
	"Administration": ["Office Coordinator","Executive Assistant","Records Clerk"],
	"Information Technology": ["Systems Administrator","Support Technician","Developer"],
	"Security": ["Security Officer","Security Analyst"],
	"Finance": ["Accountant","Payroll Specialist","Financial Analyst"],
	"Human Resources": ["Recruiter","HR Specialist"],
	"Research": ["Researcher","Lab Technician","Data Analyst"],
	"Operations": ["Operations Planner","Facilities Technician","Dispatcher"]}
const REQUIRED_DEPARTMENTS := ["Administration","Information Technology","Security"]
const SELF_EMPLOYED := ["Shopkeeper","Repair Technician","Freelance Designer","Caterer"]
const TRAITS := ["sociability","caution","curiosity","trustfulness","technical_competence"]
