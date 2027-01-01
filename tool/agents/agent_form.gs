/**
 * Makes the Google Form for people who want to be MyQalb agents, with a sheet
 * for the answers. How to run it: docs/ADMIN_GUIDE.md, under Agents.
 *
 * Runs at script.google.com, in the Google account that should own the form.
 * Running it again makes no second form: it shows the links of the first.
 */
function makeAgentForm() {
  var store = PropertiesService.getScriptProperties();
  var formId = store.getProperty('formId');
  var sheetId = store.getProperty('sheetId');

  if (!formId) {
    var form = FormApp.create('MyQalb Agent Form');
    fill_(form);
    var sheet = SpreadsheetApp.create('MyQalb Agent Form: answers');
    form.setDestination(FormApp.DestinationType.SPREADSHEET, sheet.getId());
    if (form.supportsAdvancedResponderPermissions()) form.setPublished(true);
    formId = form.getId();
    sheetId = sheet.getId();
    store.setProperties({ formId: formId, sheetId: sheetId });
  }

  Logger.log('1. Form link (send this one): ' + FormApp.openById(formId).getPublishedUrl());
  Logger.log('2. Answers link (only for the team): ' + SpreadsheetApp.openById(sheetId).getUrl());
  Logger.log('3. To change the questions: ' + FormApp.openById(formId).getEditUrl());
}

function fill_(form) {
  form.setDescription(
    'Assalamu alaikum! Ye form un logon ke liye hai jo rishte karwate hain aur MyQalb ke saath kaam karna chahte hain. '
    + '3 minute lagenge. Form dekh kar hamari team aapko call karegi.\n\n'
    + 'Yahan Aadhaar number, OTP, ID ki photo ya bank ki jaankari na likhein. Hum form me ye kabhi nahi maangte.');
  form.setCollectEmail(false);
  form.setLimitOneResponsePerUser(false);
  form.setAllowResponseEdits(false);
  form.setProgressBar(false);
  form.setConfirmationMessage('Shukriya! Aapka form mil gaya. Hamari team aapko call karegi.');

  var mobile = function () {
    return FormApp.createTextValidation()
      .setHelpText('10 digit ka mobile number likhein, bina +91 ke.')
      .requireTextMatchesPattern('^[6-9][0-9]{9}$')
      .build();
  };
  var choose = function (title, choices, help) {
    var item = form.addMultipleChoiceItem().setTitle(title).setChoiceValues(choices).setRequired(true);
    if (help) item.setHelpText(help);
  };

  form.addSectionHeaderItem().setTitle('Aapke baare me');
  form.addTextItem().setTitle('Aapka poora naam').setRequired(true);
  form.addTextItem().setTitle('Aapka WhatsApp number')
    .setHelpText('10 digit. Agent banne par app me isi number se login hoga.')
    .setValidation(mobile()).setRequired(true);
  choose('Aap', ['Mahila', 'Purush']);
  form.addTextItem().setTitle('Aapki umar (saal)')
    .setHelpText('18 saal ya usse zyada.')
    .setValidation(FormApp.createTextValidation().setHelpText('18 se 99 ke beech likhein.').requireNumberBetween(18, 99).build())
    .setRequired(true);
  form.addTextItem().setTitle('Sheher aur ilaqa').setHelpText('Jaise: Delhi, Okhla').setRequired(true);

  form.addSectionHeaderItem().setTitle('Aapka kaam');
  choose('Aap kitne saal se rishte karwa rahe hain?', ['Abhi shuru karna hai', '1 se 3 saal', '4 se 10 saal', '10 saal se zyada']);
  choose('Mahine me lagbhag kitne rishton par kaam karte hain?', ['1 se 5', '6 se 15', '15 se zyada', 'Abhi koi nahi']);
  choose('Aapke paas jo rishte aate hain, unme kitne log graduate hain?', ['Zyada tar', 'Aadhe', 'Bahut kam', 'Pata nahi'],
    'MyQalb abhi un logon ke liye hai jinhone degree li hai ya college me padh rahe hain.');
  choose('Kya aap phone par app chala lete hain?', ['Haan, aaram se', 'Thodi madad chahiye hogi']);

  form.addSectionHeaderItem().setTitle('Koi jo aapko jaanta ho')
    .setHelpText('Jaise imam sahab, padosi, ya koi ghar jiska rishta aapne karwaya. Unse pehle pooch lein, hum unhe call kar sakte hain.');
  form.addTextItem().setTitle('Unka naam').setRequired(true);
  form.addTextItem().setTitle('Unka mobile number').setValidation(mobile()).setRequired(true);

  var rules = [
    'Main kisi ki profile uski marzi ke bina nahi banaunga/banaungi',
    'Main jhooti jaankari ya kisi aur ki photo nahi daalunga/daalungi',
    'Ladki 18 aur ladka 21 saal se kam ho to main uska rishta app par nahi laaunga/laaungi',
    'Main kisi ka number, photo ya jaankari kisi aur ko nahi dunga/dungi',
  ];
  form.addCheckboxItem().setTitle('Hamare niyam').setHelpText('Charon par tick karein.')
    .setChoiceValues(rules).setRequired(true)
    .setValidation(FormApp.createCheckboxValidation().setHelpText('Charon niyam par tick zaroori hai.').requireSelectExactly(rules.length).build());
  form.addCheckboxItem().setTitle('Aapki ijazat')
    .setHelpText('Aapki jaankari sirf MyQalb ki team dekhegi, aur sirf isi kaam ke liye.')
    .setChoiceValues(['MyQalb mujhe call ya WhatsApp kar sakta hai, aur meri ye jaankari rakh sakta hai']).setRequired(true);
}
