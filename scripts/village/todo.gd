extends RefCounted
## "Việc làng": everything there is to do in the village and where, as the web build lists it (src/ui/village-jobs.js).


static func list(D: Dictionary) -> Array:
	return [
		["Nói chuyện với dân làng", "Lại gần ai đó. Người đang bận (nhảy dây, đọc báo, nấu cơm…) phải đợi xong việc."],
		["Chơi trò dân gian", "Tí Lém (Caro) và Ông Tư (Cờ gánh) ở sân đình, Bà Năm (Ô ăn quan) dưới gốc đa. Chưa có sỏi thì chơi bằng bộ mượn của Bà Năm."],
		["Nhặt sỏi, đá quan", "Các đống sỏi có dấu vàng gần Bà Năm và bờ sông. Đủ bộ riêng được thưởng %d xu." % D.SET_XU],
		["Trồng rau, thu hoạch", "Vườn rau cạnh nhà Bà Ba. Hạt giống mua ở chợ Cô Lan."],
		["Câu cá, bắt cá bằng tay", "Bến câu bên sông và bờ ao chùa; bắt cá ở bờ ao phía tây."],
		["Chạy, nhảy", "Chạy: nút Chạy, hoặc giữ phím Shift. Nhảy: nút Nhảy, hoặc phím cách. Vừa chạy vừa nhảy thì qua được mương."],
		["Bơi", "Đi thẳng xuống sông là bơi, nón áo để lại trên bờ. Qua cầu thì khỏi ướt."],
		["Leo cây", "Đứng sát gốc dừa, gốc đa hay cây nào cũng leo được. Cây xoài thì có trái mà hái (bên kia sông, Làng Bên)."],
		["Đi giữa ruộng, vườn", "Đi trên bờ ruộng thôi: giẫm lúa, giẫm rau là hư và bị la đó."],
		["Cày ruộng, cấy lúa", "Bảng \"Cày ruộng\", \"Cấy lúa\" ở cánh đồng phía tây."],
		["Cưỡi trâu", "Con trâu nghỉ cạnh cánh đồng."],
		["Giao báo", "Bảng \"Nhận báo đi giao\" cạnh cổng làng."],
		["Múa", "Sân khấu quan họ bên Đường làng nghề."],
		["Hát quan họ, hát đối", "Nói chuyện với Liền anh, Liền chị khi họ nghỉ."],
		["Làm thơ", "Nói chuyện với Ông Đồ ở Đường làng nghề."],
		["Thuê nhà, xây nhà, trang trí", "Nhà cho thuê (%d xu) gần giữa làng; đất xây nhà (%d xu) cạnh cánh đồng. Đồ đạc mua ở chợ." % [D.RENT, D.BUILD]],
		["Đánh đu, đánh chuông, ngồi chõng", "Lại gần xích đu, chuông chùa hay chõng tre rồi bấm nút xanh."],
		["Bán, mua, tặng quà", "Túi đồ: bán và mua ở chợ Cô Lan, tặng quà cho người đang đứng gần."],
	]
