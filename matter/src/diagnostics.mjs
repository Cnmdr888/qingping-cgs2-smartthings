import {ClusterModel} from '@matter/model';
import {ClusterType} from '@matter/types';
import {ClusterBehavior} from '@matter/main';
export const model = new ClusterModel({
    id:0xfff1fc01, name:'QingpingDiagnostics', revision:1, children:[
        {tag:'attribute',id:0,name:'NoiseLevel',type:'single',access:'R V',conformance:'M',quality:'X',default:null},
        {tag:'attribute',id:1,name:'VocIndex',type:'uint16',access:'R V',conformance:'M',quality:'X',default:null},
    ],
});
export const QingpingDiagnostics = ClusterType(model);
export const QingpingDiagnosticsServer = ClusterBehavior.for(QingpingDiagnostics,model);
