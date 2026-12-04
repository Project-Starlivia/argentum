// The cases of tests/, to load into the editor.
const inputs = import.meta.glob<string>("../../tests/*/*/input.ag", {
  query: "?raw",
  import: "default",
  eager: true,
});

export type Example = { group: string; name: string; source: string };

const sample = `# Aequo animo audi.
titulus: Argentum me spectat
auctoritas!
notae: [argentum, argentum, fortasse argentum]

factum: "
	Cochlearia ex argento fiunt.
	Meum non est argenteum,
	sed cochlear ipsum errat.
	"
	fons: somnium

factum: Glans argentea non exstat.
	deinde: Quid ergo erat illud heri?
	deinde: "Noli eam \\"glandem\\" vocare"

agenda:
	- A luna veniam petere
	- Lac emere
`;

export const examples: Example[] = [
  { group: "README", name: "sample", source: sample },
  ...Object.entries(inputs)
    .map(([path, source]) => {
      const [group, name] = path.split("/").slice(-3);
      return { group: `tests/${group}`, name, source };
    })
    // valid before invalid, then by number.
    .sort(
      (a, b) =>
        b.group.localeCompare(a.group) || a.name.localeCompare(b.name),
    ),
];
