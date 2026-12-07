// Evaluate every spline in a GENIE spline file with GENIE's own code
// (genie::Spline::Evaluate), as a reference for NuGENIE's XSecSpline.
//
// Usage, in the GENIE container:
//   root -l -b -q 'dump_splines.C("xsec.xml", "G18_02a_00_000", "out.txt")'
//
// For every spline the output has a line "spline <name>", then lines "E xsec"
// (GeV, GeV^-2, full precision) at each knot and halfway between knots, and at one
// energy below and one above the knots. The last knot itself is left out: there,
// GENIE reads past the end of ROOT's knot array.

R__ADD_INCLUDE_PATH(/opt/genie/src)
#include "Framework/Utils/XSecSplineList.h"
#include "Framework/Numerical/Spline.h"

void dump_splines(const char * xml, const char * tune, const char * out)
{
    genie::XSecSplineList * list = genie::XSecSplineList::Instance();
    list->LoadFromXml(xml);
    list->SetCurrentTune(tune);

    FILE * f = fopen(out, "w");
    for (const std::string & name : *list->GetSplineKeys()) {
    const genie::Spline * spl = list->GetSpline(name);
    int n = spl->NKnots();
    std::vector<double> energies;
    energies.push_back(0.5 * spl->GetKnotX(0));               // below the knots
    for (int i = 0; i < n - 1; i++) {
      double e0 = spl->GetKnotX(i), e1 = spl->GetKnotX(i + 1);
      energies.push_back(e0);                                 // a knot
      energies.push_back(0.5 * (e0 + e1));                    // halfway to the next
    }
    energies.push_back(2.0 * spl->GetKnotX(n - 1));           // above the knots

    fprintf(f, "spline %s\n", name.c_str());
    for (double e : energies) fprintf(f, "%.17g %.17g\n", e, spl->Evaluate(e));
  }
  fclose(f);
}
