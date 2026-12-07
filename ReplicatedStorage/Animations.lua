local rs = game:GetService("ReplicatedStorage")

local module = {}

module["LeftTurn"] = "rbxassetid://99686775041694"
module["RightTurn"] = "rbxassetid://134112151946157"
module["CrouchedLeftTurn"] = "rbxassetid://118868456672616"
module["CrouchedRightTurn"] = "rbxassetid://140347284920628"

module["VaultOverRight"] = "rbxassetid://130562784901726"
module["VaultOverLeft"] = "rbxassetid://127616922697578"
module["VaultOverMoveRight"] = "rbxassetid://92551901240001"
module["VaultOverMoveLeft"] = "rbxassetid://125265494417218"
module["VaultOntoRight"] = "rbxassetid://104218594882016"
module["VaultOntoLeft"] = "rbxassetid://115285150185732"
module["VaultGetOff"] = "rbxassetid://101739062347279"
module["SlideOverRight"] = "rbxassetid://136647864812073"
module["SlideOverLeft"] = "rbxassetid://78568510601579"
module["RollOverRight"] = "rbxassetid://113265112578574"
module["RollOverLeft"] = "rbxassetid://84022117450149"
module["RollOffRight"] = "rbxassetid://124314135772420"
module["RollOffLeft"] = "rbxassetid://120886139535089"
module["JumpOntoRight"] = "rbxassetid://121796085347125"
module["JumpOntoLeft"] = "rbxassetid://74029445015864"

module["WalkLeft"] = "rbxassetid://70490128336469"
module["WalkRight"] = "rbxassetid://73500459367229"
module["RunLeft"] = "rbxassetid://116122578218823"
module["RunRight"] = "rbxassetid://122949348435860"
module["HighstopLeft"] = "rbxassetid://88296528287985"
module["HighstopRight"] = "rbxassetid://125392462609920"
module["WalkFrontwardsRight"] = "rbxassetid://86357524393713"
module["WalkFrontwardsLeft"] = "rbxassetid://124045472562448"
module["WalkBackwardsRight"] = "rbxassetid://130377494444340"
module["WalkBackwardsLeft"] = "rbxassetid://111758403237524"

module["WalkLeftCrouched"] = "rbxassetid://120301124216823"
module["WalkRightCrouched"] = "rbxassetid://100193316431919"
module["RunLeftCrouched"] = "rbxassetid://102215036507533"
module["RunRightCrouched"] = "rbxassetid://116659126159676"
module["WalkFrontwardsRightCrouched"] = "rbxassetid://77051854705024"
module["WalkFrontwardsLeftCrouched"] = "rbxassetid://131242819930268"
module["WalkBackwardsRightCrouched"] = "rbxassetid://120362954207835"
module["WalkBackwardsLeftCrouched"] = "rbxassetid://123970373375077"

module["CrawlFrontwardsRight"] = "rbxassetid://103298166007995"
module["CrawlFrontwardsLeft"] = "rbxassetid://112993765833808"
module["CrawlSidewaysRight"] = "rbxassetid://126696428388107"
module["CrawlSidewaysLeft"] = "rbxassetid://113400940380870"
module["CrawlBackwardsRight"] = "rbxassetid://95005634733373"
module["CrawlBackwardsLeft"] = "rbxassetid://95005634733373"

module["IdleStanding"] = "rbxassetid://78239163756288"
module["IdleStandingArms"] = "rbxassetid://81999450651427"
module["IdleStandingArmsBehind"] = "rbxassetid://91251950903617"
module["IdleWalking"] = "rbxassetid://90904591412356"
module["IdleRunning"] = "rbxassetid://76943608127236"
module["IdleWalkingBothArms"] = "rbxassetid://94790023868534"
module["IdleWalkingArmsFree"] = "rbxassetid://137084377027600"
module["IdleSidestepping"] = "rbxassetid://97416333363808"
module["IdleBacktracking"] = "rbxassetid://85124665336374"

module["CrouchDown"] = "rbxassetid://137082039100862"
module["CrouchUp"] = "rbxassetid://100857323391192"
module["GoProne"] = "rbxassetid://132481337666647"
module["GetUpProne"] = "rbxassetid://71305374629290"

module["PanicFall1"] = "rbxassetid://121090146676344"
module["PanicFall2"] = "rbxassetid://76866634588948"
module["QuickGetUp1"] = "rbxassetid://73124214703556"
module["QuickGetUp2"] = "rbxassetid://74792593134072"

module["GetOnBackLeft"] = "rbxassetid://118848213741457"
module["GetOnBackRight"] = "rbxassetid://71622640003126"
module["GetOffBackLeftLeft"] = "rbxassetid://129699544712951"
module["GetOffBackLeftRight"] = "rbxassetid://130837671039974"
module["GetOffBackRightLeft"] = "rbxassetid://126590644449070"
module["GetOffBackRightRight"] = "rbxassetid://106480857510443"
module["OnBackIdleLeft"] = "rbxassetid://114342853689195"
module["OnBackIdleRight"] = "rbxassetid://135940674807077"

module["IdleProne"] = "rbxassetid://111018200145146"
module["IdleProneArms"] = "rbxassetid://140264521973538"
module["IdleStandingCrouched"] = "rbxassetid://90541050340406"
module["IdleStandingArmsCrouched"] = "rbxassetid://139716343054776"
module["IdleWalkingCrouched"] = "rbxassetid://126794636419865"
module["IdleWalkingArmsCrouched"] = "rbxassetid://77449489761376"
module["IdleSidesteppingCrouched"] = "rbxassetid://111496166334761"
module["IdleBacktrackingCrouched"] = "rbxassetid://100406902368645"
module["CoverRunningIdle"] = "rbxassetid://116572260423854"

module["ExhaustedOverlay"] = "rbxassetid://78107150074246"
module["FellDownOverlay"] = "rbxassetid://76996079289019"

module["Blinded"] = "rbxassetid://139568736564561"
module["ConcussedStanding"] = "rbxassetid://134144742438818"

module["RadioPullOut"] = "rbxassetid://114119713944479"
module["RadioPullOutAndOn"] = "rbxassetid://80687208336033"
module["RadioTurnOn"] = "rbxassetid://128734062681153"
module["RadioTurnOff"] = "rbxassetid://98675250789658"
module["RadioPullBack"] = "rbxassetid://125112265013193"
module["RadioTurnOffAndPullBack"] = "rbxassetid://122066273064247"

module["RadioAdditionalPullOut"] = "rbxassetid://96892942226502"
module["RadioAdditionalPullBack"] = "rbxassetid://86875498513828"
module["RadioAdditionalIdle"] = "rbxassetid://115860557567356"

module["ChoosingWavelengthPullOut"] = "rbxassetid://72832490770988"
module["ChoosingWavelength"] = "rbxassetid://82022293352061"
module["ChoosingWavelengthActive"] = "rbxassetid://108132579775040"
module["ChoosingWavelengthFinished"] = "rbxassetid://115722697690184"
module["AttemptingPingRadio"] = "rbxassetid://97082185598730"

module["RadioOffProne"] = "rbxassetid://133056450005096"
module["RadioOnProne"] = "rbxassetid://78621393332776"
module["RadioOffCrawl"] = "rbxassetid://98690148316827"
module["RadioOnCrawl"] = "rbxassetid://109231528359274"

module["FlashlightPullOut"] = "rbxassetid://128133779675961"
module["FlashlightPullOutProne"] = "rbxassetid://123046679801977"
module["FlashlightTurnOnPullOut"] = "rbxassetid://111264894616513"
module["FlashlightPullBack"] = "rbxassetid://115564218904051"
module["FlashlightPullBackProne"] = "rbxassetid://129165576849146"
module["FlashlightTurnOffPullBack"] = "rbxassetid://99993267112558"
module["FlashlightTurnOn"] = "rbxassetid://139582923728401"
module["FlashlightTurnOnProne"] = "rbxassetid://100515011953164"
module["FlashlightTurnOff"] = "rbxassetid://72012560070142"
module["FlashlightTurnOffProne"] = "rbxassetid://138169625982737"

module["FlashlightTightenPullOut"] = "rbxassetid://107520524569213"
module["FlashlightTightenIdle"] = "rbxassetid://103342267587256"
module["FlashlightTightenActive"] = "rbxassetid://87500163935733"

module["FlashlightAdditionalPullOut"] = "rbxassetid://123199766134992"
module["FlashlightAdditionalPullBack"] = "rbxassetid://94320529165691"
module["FlashlightAdditionalIdle"] = "rbxassetid://137921133609133"
module["FlashlightAdditionalTurnOn"] = "rbxassetid://135393032900102"
module["FlashlightAdditionalIdleOn"] = "rbxassetid://127134146522177"
module["FlashlightAdditionalTurnOff"] = "rbxassetid://72426669128205"

module["RadioOnIdle"] = "rbxassetid://119037994060280"
module["RadioOffIdle"] = "rbxassetid://98288029138020"
module["RadioRun"] = "rbxassetid://108932551803834"
module["RadioWalk"] = "rbxassetid://115278775987659"

module["FlashlightOnIdle"] = "rbxassetid://118283632662942"
module["FlashlightOffIdle"] = "rbxassetid://83578969071783"
module["FlashlightOnRun"] = "rbxassetid://100133183417725"
module["FlashlightOffRun"] = "rbxassetid://136776243848506"
module["FlashlightOnWalk"] = "rbxassetid://109682558873882"
module["FlashlightOffWalk"] = "rbxassetid://134932903079149"

module["FlashlightOffProne"] = "rbxassetid://120028908437418"
module["FlashlightOnProne"] = "rbxassetid://85019129118754"
module["FlashlightOffCrawl"] = "rbxassetid://128162355451732"
module["FlashlightOnCrawl"] = "rbxassetid://106719955329369"

module["FlashlightMalfunctioned1"] = "rbxassetid://108244293200759"
module["FlashlightMalfunctioned2"] = "rbxassetid://135832481357846"

module["PutBackRadioPullOutFlash"] = "rbxassetid://100567756194732"
module["PutBackFlashPullOutRadio"] = "rbxassetid://111785152266478"
module["DiscardRadio"] = "rbxassetid://108997325187833"
module["DiscardFlashlight"] = "rbxassetid://98785138965311"

module["FlashlightPreparingThrow"] = "rbxassetid://73711574520151"
module["FlashlightOverhandThrow"] = "rbxassetid://105299471720140"
module["FlashlightUnderhandThrow"] = "rbxassetid://104016004831739"
module["RadioPreparingThrow"] = "rbxassetid://75330392010739"
module["RadioOverhandThrow"] = "rbxassetid://129179038201846"
module["RadioUnderhandThrow"] = "rbxassetid://97761671510673"

module["FlashlightCrouchedPickUp"] = "rbxassetid://104203716449815"
module["FlashlightCrouchedTurnOffPickUp"] = "rbxassetid://103788951821804"
module["FlashlightPickUp"] = "rbxassetid://90367892544166"
module["FlashlightTurnOffPickUp"] = "rbxassetid://78391868488702"

module["WalkieTalkieCrouchedPickUp"] = "rbxassetid://139336351232133"
module["WalkieTalkieCrouchedTurnOffPickUp"] = "rbxassetid://121988361008672"
module["WalkieTalkiePickUp"] = "rbxassetid://136023945687830"
module["WalkieTalkieTurnOffPickUp"] = "rbxassetid://135276416600622"

module["InventoryIdle"] = "rbxassetid://116683261380190"
module["InventoryWalkieTalkieInteract"] = "rbxassetid://118086085200278"
module["InventoryWalkieTalkieIdle"] = "rbxassetid://130695119718409"

module["InventoryFlashlightInteract"] = "rbxassetid://112931153343276"
module["InventoryFlashlightIdle"] = "rbxassetid://134921355131085"

module["FlashlightVaultIdle"] = "rbxassetid://103807826137423"
module["WalkieTalkieVaultIdle"] = "rbxassetid://106958575113413"

module["LeanRight"] = "rbxassetid://99660249883437"
module["LeanLeft"] = "rbxassetid://123211554356475"
module["CrouchedLeanRight"] = "rbxassetid://74091530861097"
module["CrouchedLeanLeft"] = "rbxassetid://112060105664758"

module["VelesStandingIdle1"] = "rbxassetid://135800714089032"
module["VelesStandingIdle2"] = "rbxassetid://97083389275928"
module["VelesStandingIdle3"] = "rbxassetid://115287964452518"

module["VelesWalkingIdle1"] = "rbxassetid://78578773883896"
module["VelesWalkingIdle2"] = "rbxassetid://90716738278177"
module["VelesWalkingIdle3"] = "rbxassetid://83716631395469"

module["VelesProneIdle1"] = "rbxassetid://115552928497555"
module["VelesProneIdle2"] = "rbxassetid://97817720620714"

module["VelesCrawlingIdle1"] = "rbxassetid://120300397829425"
module["VelesCrawlingIdle2"] = "rbxassetid://76904194844722"

module["VelesCrawlingSidewaysRight"] = "rbxassetid://77102934775546"
module["VelesCrawlingSidewaysLeft"] = "rbxassetid://126190635177044"

module["VelesCrawlingBackwards"] = "rbxassetid://94339043462587"

module["VelesRunningIdle1"] = "rbxassetid://92803964376769"
module["VelesRunningIdle2"] = "rbxassetid://117514945618072"
module["VelesRunningIdle3"] = "rbxassetid://83657006054944"

module["VelesShortstock"] = "rbxassetid://73378668359770"

module["VelesPrecisionRifleAddItemIdle"] = "rbxassetid://89409417509972"
module["VelesPrecisionRifleVaultIdle"] = "rbxassetid://140379501948369"
module["VelesPrecisionRifleRunVaultIdle"] = "rbxassetid://109128376589630"
module["VelesPrecisionRiflePanicFallIdle"] = "rbxassetid://92678946805948"

module["VelesPrecisionRifleChamber"] = "rbxassetid://106558700871254"
module["VelesPrecisionRifleDiscard"] = "rbxassetid://106225647726553"
module["VelesPrecisionRifleGunbash"] = "rbxassetid://78994398708203"

module["VelesPrecisionRifleFoolishActionStart"] = "rbxassetid://116946374630195"
module["VelesPrecisionRifleFoolishActionIdle"] = "rbxassetid://131448528296586"
module["VelesPrecisionRifleFoolishActionEnd"] = "rbxassetid://93964249444632"

module["VelesPrecisionRifleSafetyForwards"] = "rbxassetid://105544826222095"
module["VelesPrecisionRifleSafetyBackwards"] = "rbxassetid://116365554350343"

module["VelesPrecisionRifleInspectStart"] = "rbxassetid://103402485800628"
module["VelesPrecisionRifleInspectIdle"] = "rbxassetid://72891677383049"
module["VelesPrecisionRifleInspectEnd"] = "rbxassetid://122592633817886"

module["VelesPrecisionRifleAimLowStart"] = "rbxassetid://94323049257071"
module["VelesPrecisionRifleAimLowIdle"] = "rbxassetid://81134070712878"
module["VelesPrecisionRifleAimLowEnd"] = "rbxassetid://99259339598523"
module["VelesPrecisionRifleShoulderAimStart"] = "rbxassetid://101427915026278"
module["VelesPrecisionRifleShoulderAimIdle"] = "rbxassetid://87188937286840"
module["VelesPrecisionRifleShoulderStyleAimIdle"] = "rbxassetid://128642983663094"
module["VelesPrecisionRifleShoulderAimEnd"] = "rbxassetid://104764660797357"

module["VelesPrecisionRifleFiring"] = "rbxassetid://116791758434778"
module["VelesPrecisionRifleShoulderFiring"] = "rbxassetid://123685877184418"

module["VelesStateSemi"] = "rbxassetid://99016822249179"

module.GetAnimation = function(name: string): string
    return module[name]
end

module.GetAnimationInstance = function(name: string): Animation
    local potentialAnimation = rs.PreloadedAnimations:FindFirstChild(name)
    if not potentialAnimation then
        repeat task.wait() potentialAnimation = rs.PreloadedAnimations:FindFirstChild(name) until potentialAnimation
    end
    return potentialAnimation
end

return module