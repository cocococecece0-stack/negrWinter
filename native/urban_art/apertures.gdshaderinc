// Proportions in the structural grid. Both the solid envelope and its
// distant pass call these functions before filtering to pixel coverage.
vec2 tower_margin(float zone, float form, vec2 cell, float pitch, float seed) {
	float column = mod(cell.x+form,3.);
	float belt = mod(cell.y+floor(5.*seed),7.);
	if (zone==0.) {
		// Paired vertical bays and a wide, shadowed mechanical spandrel.
		float pier = column==0. ? .18 : .073;
		if (form==1.) pier += .109;
		return vec2(pier, belt==0. ? .61 : (form==1. ? .36 : .225));
	}
	if (zone==1.) {
		return vec2(column==1. ? .32 : .236,cell.y<3. ? .33 : .42+.102*mod(form,2.));
	}
	if (zone==2.) {
		float screen = mod(floor(cell.y/3.)+cell.x+form,4.);
		return vec2(screen==0. ? .31 : .142,screen==0. ? .49 : .326);
	}
	return vec2(column==1. && form==3. ? .107 : .045,
			belt==0. ? .322 : (mod(cell.y+form,3.)==1. ? .066 : .131));
}

vec2 northern_opening(int district, int series, int row, int column, bool back) {
	if (row==0) return vec2(.33,.275);
	int index = (column+series)%3;
	if (district==2 || district==3 || district==6 || district==7) {
		// Continuous factory clerestories, vertical boiler-light strips,
		// tall depot panes and the horizontal hangar transfer band.
		if (district==6) return vec2(index==0 ? .234 : .321,.383);
		if (district==2) return vec2(.413,row%2==1 ? .158 : .219);
		if (district==7) return vec2(.431,.159);
		return vec2(.39,index==1 ? .286 : .184);
	}
	if (row<4 && !back) return vec2(.33,.275);
	if (district==1) return vec2(.264,.314);
	if (district==4) return vec2(index==1 ? .359 : .414,.297);
	if (district==5) return vec2(.386,row%4==0 ? .171 : .324);
	if (back && index==0) return vec2(.208,.296);
	return vec2(.33,.275);
}
