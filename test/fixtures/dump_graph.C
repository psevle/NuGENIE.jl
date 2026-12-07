// Write the points of one TGraph in a ROOT file as text, at full precision.
//
// Usage: root -l -b -q 'dump_graph.C("file.root", "dir/graph", "out.txt")'

void dump_graph(const char * rootfile, const char * name, const char * out)
{
  TFile file(rootfile);
  TGraph * graph = (TGraph *) file.Get(name);
  if (!graph) { printf("no graph %s in %s\n", name, rootfile); return; }
  FILE * f = fopen(out, "w");
  for (int i = 0; i < graph->GetN(); i++)
    fprintf(f, "%.17g %.17g\n", graph->GetX()[i], graph->GetY()[i]);
  fclose(f);
}
