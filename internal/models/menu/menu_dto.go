package menu

type FoodEnginePayload []FoodEnginePayloadChild

type FoodEnginePayloadChild struct {
	ID              string                        `json:"id"`
	Sex             string                        `json:"sex"`
	UsiaBulan       int                           `json:"usia_bulan"`
	BeratKg         float64                       `json:"berat_kg"`
	PanjangCm       float64                       `json:"panjang_cm"`
	PreferensiHarga string                        `json:"preferensi_harga,omitempty"`
	Alergi          []string                      `json:"alergi,omitempty"`
	LingkarKepalaCm float64                       `json:"lingkar_kepala_cm,omitempty"`
	RiwayatBerat    [][]any                       `json:"riwayat_berat,omitempty"`
	ResepDokter     *FoodEnginePayloadResepDokter `json:"resep_dokter,omitempty"`
	Kondisi         []FoodEnginePayloadKondisi    `json:"kondisi,omitempty"`
}

type GenerateMenuRequest struct {
	TanggalMulai  string                                  `json:"tanggal_mulai"`
	Anak          []FoodEnginePayloadChild                `json:"anak"`
	CatatanDokter map[string]FoodEngineCatatanDokterInput `json:"catatan_dokter"`
}

type FoodEngineCatatanDokterInput struct {
	NamaDokter         string                              `json:"nama_dokter"`
	NomorStr           string                              `json:"nomor_str"`
	Durasi             FoodEngineDurasiInput               `json:"durasi"`
	TargetHarian       FoodEngineTargetHarianInput         `json:"target_harian"`
	Tekstur            string                              `json:"tekstur"`
	Tujuan             string                              `json:"tujuan"`
	PantanganBahan     []string                            `json:"pantangan_bahan"`
	BumbuDihindari     []string                            `json:"bumbu_dihindari"`
	CaraMasakDihindari []string                            `json:"cara_masak_dihindari"`
	BahanPrioritas     []FoodEngineBahanPrioritasInput     `json:"bahan_prioritas,omitempty"`
	CaraMasakPrioritas []FoodEngineCaraMasakPrioritasInput `json:"cara_masak_prioritas,omitempty"`
	BatasGula          *FoodEngineBatasInput               `json:"batas_gula,omitempty"`
	BatasGaram         *FoodEngineBatasInput               `json:"batas_garam,omitempty"`
	TargetEvaluasi     string                              `json:"target_evaluasi,omitempty"`
}

type FoodEngineBahanPrioritasInput struct {
	Bahan         string `json:"bahan"`
	MaksPerMinggu any    `json:"maks_per_minggu"`
}

type FoodEngineCaraMasakPrioritasInput struct {
	Cara          string `json:"cara"`
	MaksPerMinggu any    `json:"maks_per_minggu"`
}

type FoodEngineDurasiInput struct {
	Mulai   string `json:"mulai"`
	Selesai string `json:"selesai"`
}

type FoodEngineTargetHarianInput struct {
	EnergiKkal float64 `json:"energi_kkal"`
	ProteinG   float64 `json:"protein_g"`
	LemakG     float64 `json:"lemak_g"`
	KarboG     float64 `json:"karbo_g"`
}

type FoodEngineBatasInput struct {
	Mode         string   `json:"mode"`
	MaksGPerHari *float64 `json:"maks_g_per_hari,omitempty"`
}

type FoodEnginePayloadResepDokter struct {
	Tingkat         *string                    `json:"tingkat"`
	NamaDokter      string                     `json:"nama_dokter"`
	NomorStr        *string                    `json:"nomor_str"`
	KomposisiPerKg  FoodEnginePayloadKomposisi `json:"komposisi_per_kg"`
	CatatanTambahan string                     `json:"catatan_tambahan"`
}

type FoodEnginePayloadKomposisi struct {
	EnergiKkal    float64 `json:"energi_kkal"`
	ProteinG      float64 `json:"protein_g"`
	NatriumMgMaks float64 `json:"natrium_mg_maks"`
}

type FoodEnginePayloadKondisi struct {
	ID          string `json:"id"`
	HariKe      int    `json:"hari_ke"`
	SesakNapas  bool   `json:"sesak_napas"`
	NapasCepat  bool   `json:"napas_cepat"`
	DemamTinggi bool   `json:"demam_tinggi"`
}

type FoodEngineResponse struct {
	Meta       FoodEngineResponseMeta  `json:"meta"`
	Hari       []FoodEngineHariPayload `json:"hari"`
	Catatan    *FoodEngineCatatan      `json:"catatan,omitempty"`
	HTTPStatus int                     `json:"-"`
	RawBody    string                  `json:"-"`
}

type FoodEngineResponseMeta struct {
	TotalHari    int    `json:"total_hari"`
	JumlahAnak   int    `json:"jumlah_anak"`
	TanggalMulai string `json:"tanggal_mulai"`
}

type FoodEngineHariPayload struct {
	Meta    FoodEngineMeta    `json:"meta"`
	Anak    []FoodEngineAnak  `json:"anak"`
	Catatan FoodEngineCatatan `json:"catatan"`
}

type FoodEngineAnakDirujuk struct {
	ID    string   `json:"id"`
	Pesan []string `json:"pesan"`
}

type FoodEngineCatatan struct {
	Peringatan             []string                `json:"peringatan"`
	PeringatanKecukupan    []string                `json:"peringatan_kecukupan"`
	AnakPerluCatatanDokter []string                `json:"anak_perlu_catatan_dokter"`
	AnakDirujuk            []FoodEngineAnakDirujuk `json:"anak_dirujuk,omitempty"`
}

type FoodEngineMeta struct {
	HariKe     int    `json:"hari_ke"`
	HariLabel  string `json:"hari_label"`
	Tanggal    string `json:"tanggal"`
	JumlahSesi int    `json:"jumlah_sesi"`
}

type FoodEngineAnak struct {
	ID          string                `json:"id"`
	Nama        string                `json:"nama"`
	Pertumbuhan FoodEnginePertumbuhan `json:"pertumbuhan"`
	Kebutuhan   FoodEngineKebutuhan   `json:"kebutuhan"`
	Menu        FoodEngineMenu        `json:"menu"`
}

type FoodEnginePertumbuhan struct {
	Nama      string             `json:"nama"`
	UsiaBulan int                `json:"usia_bulan"`
	BeratKg   float64            `json:"berat_kg"`
	PanjangCm float64            `json:"panjang_cm"`
	ZScores   map[string]float64 `json:"z_scores"`
	Status    map[string]string  `json:"status"`
	Label     map[string]string  `json:"label"`
	Action    string             `json:"action"`
	Pesan     []string           `json:"pesan"`
}

type FoodEngineKebutuhan struct {
	Sumber  string                  `json:"sumber"`
	Energi  float64                 `json:"energi"`
	Protein float64                 `json:"protein"`
	Lemak   float64                 `json:"lemak"`
	Karbo   float64                 `json:"karbo"`
	PerSesi FoodEngineMakroSelingan `json:"per_sesi"`
	Pesan   []string                `json:"pesan"`
}

type FoodEngineMenu struct {
	Sesi        map[string]FoodEngineSesi     `json:"sesi"`
	Selingan    map[string]FoodEngineSelingan `json:"selingan"`
	ProteinHari *FoodEngineProteinHari        `json:"protein_hari,omitempty"`
}

type FoodEngineProteinHari struct {
	PerSesi        map[string]string `json:"per_sesi"`
	PendampingHati *string           `json:"pendamping_hati"`
	Catatan        []string          `json:"catatan"`
}

type FoodEngineSesi struct {
	Bahan        []FoodEngineBahan              `json:"bahan"`
	PanduanMasak FoodEnginePanduanMasak         `json:"panduan_masak"`
	Makro        map[string]FoodEngineMakroItem `json:"makro"`
	Pesan        []string                       `json:"pesan"`
}

type FoodEngineSelingan struct {
	Tipe              string                  `json:"tipe"`
	ResepID           string                  `json:"resep_id"`
	KelompokUmurResep string                  `json:"kelompok_umur_resep"`
	Tekstur           string                  `json:"tekstur"`
	Bahan             []FoodEngineBahan       `json:"bahan"`
	TotalGramMatang   float64                 `json:"total_gram_matang"`
	SkalaResep        float64                 `json:"skala_resep"`
	Makro             FoodEngineMakroSelingan `json:"makro"`
	Resep             FoodEngineResepSelingan `json:"resep"`
	FokusMikro        []string                `json:"fokus_mikro"`
	Catatan           []string                `json:"catatan"`
	Pesan             []string                `json:"pesan"`
}

type FoodEngineBahan struct {
	Slot        string                 `json:"slot"`
	Kode        string                 `json:"kode"`
	Nama        string                 `json:"nama"`
	GramMentah  float64                `json:"gram_mentah"`
	GramMatang  float64                `json:"gram_matang"`
	Satuan      string                 `json:"satuan"`
	Energi      float64                `json:"energi"`
	Protein     float64                `json:"protein"`
	Lemak       float64                `json:"lemak"`
	Karbo       float64                `json:"karbo"`
	Harga       string                 `json:"harga"`
	Substitutes []FoodEngineSubstitute `json:"pengganti"`
}

type FoodEngineSubstitute struct {
	Kode              string   `json:"kode"`
	Nama              string   `json:"nama"`
	Kategori          string   `json:"kategori"`
	Satuan            string   `json:"satuan"`
	GramMentah        float64  `json:"gram_mentah"`
	GramMatang        float64  `json:"gram_matang"`
	Energi            float64  `json:"energi"`
	Protein           float64  `json:"protein"`
	Lemak             float64  `json:"lemak"`
	Karbo             float64  `json:"karbo"`
	MakroDijaga       string   `json:"makro_dijaga"`
	PersenMakroDijaga *float64 `json:"persen_makro_dijaga"`
	Jarak             float64  `json:"jarak"`
	Catatan           []string `json:"catatan"`
}

type FoodEnginePanduanMasak struct {
	UsiaLabel    string            `json:"usia_label"`
	Tekstur      string            `json:"tekstur"`
	JenisMasakan string            `json:"jenis_masakan"`
	ResepNama    string            `json:"resep_nama"`
	WaktuMasak   string            `json:"waktu_masak"`
	Catatan      string            `json:"catatan"`
	CaraMasak    map[string]string `json:"cara_masak,omitempty"`
	Bumbu        []FoodEngineBumbu `json:"bumbu"`
	Langkah      []string          `json:"langkah"`
}

type FoodEngineBumbu struct {
	Nama   string   `json:"nama"`
	Satuan string   `json:"satuan"`
	Gram   *float64 `json:"gram,omitempty"`
}

type FoodEngineResepSelingan struct {
	Nama    string   `json:"nama"`
	Langkah []string `json:"langkah"`
}

type FoodEngineMakroItem struct {
	Dapat  float64 `json:"dapat"`
	Target float64 `json:"target"`
	Persen float64 `json:"persen"`
}

type FoodEngineMakroSelingan struct {
	Energi  float64 `json:"energi"`
	Protein float64 `json:"protein"`
	Lemak   float64 `json:"lemak"`
	Karbo   float64 `json:"karbo"`
}
type RecalculateSesiInput FoodEngineSesi

type RecalculateRecipesRequest struct {
	Resep []RecalculateRecipeItem `json:"resep"`
}
type RecalculateRecipeItem struct {
	RequestID           string                        `json:"request_id"`
	Sesi                RecalculateSesiInput          `json:"sesi"`
	Anak                FoodEnginePayloadChild        `json:"anak"`
	CatatanDokter       *FoodEngineCatatanDokterInput `json:"catatan_dokter"`
	TanggalSesi         string                        `json:"tanggal_sesi"`
	Slot                string                        `json:"slot"`
	KodePengganti       string                        `json:"kode_pengganti"`
	GramMentahPengganti float64                       `json:"gram_mentah_pengganti"`
	GramMatangPengganti float64                       `json:"gram_matang_pengganti"`
}
type RecalculateRecipesResponse struct {
	Hasil []RecalculateRecipeItemResult `json:"hasil"`
}
type RecalculateRecipeItemResult struct {
	RequestID    string                  `json:"request_id"`
	PanduanMasak *FoodEnginePanduanMasak `json:"panduan_masak,omitempty"`
	Error        string                  `json:"error,omitempty"`
}

type GenerateMenuResult struct {
	Status  string              `json:"status"`
	Message string              `json:"message"`
	Summary GenerateMenuSummary `json:"summary"`
	Details GenerateMenuDetails `json:"details"`
}

type GenerateMenuSummary struct {
	TotalChildren int `json:"total_children"`
	SuccessCount  int `json:"success_count"`
	BlockedCount  int `json:"blocked_count"`
}

type GenerateMenuDetails struct {
	MenuCreated []GenerateMenuCreatedChild `json:"menu_created"`
	Blocked     []GenerateMenuBlockedChild `json:"blocked"`
}

type GenerateMenuCreatedChild struct {
	ChildID   string `json:"child_id"`
	ChildName string `json:"child_name"`
}

type GenerateMenuBlockedChild struct {
	ChildID   string `json:"child_id"`
	ChildName string `json:"child_name"`
	Status    string `json:"status"`
	Message   string `json:"message"`
}
